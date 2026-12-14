# Mapa completo do Vazio V03 — montagem e validação

Pacote: `OMDC_Mapa_Completo_Vazio_V03.zip` (3.095.128 bytes, SHA-256 `428ceea1880cdbfcdc70cb9ed1b0d16b0a021408a836602580f18869b85cc946`, 41 arquivos, hash conferido).
Branch `feature/art-v03-integration`. Nada foi enviado (sem push/merge). Baselines e goldens: **nenhum alterado**.

## 1. Estado do checkout × pacote (auditoria executada)

`tools/world/audit_mapa_vazio_v03.py` (somente leitura): **74/74 verificações ok**.

| Item | Resultado |
|---|---|
| 9 layouts `world/layouts/*.txt` | idênticos byte a byte ao snapshot do pacote e ao `implantacao_vazio_v03.json` |
| Cenas regionais (9) | existem |
| Pontes | 8 em `WorldMap.BRIDGES` = 8 do plano; cada uma com marcador nos dois layouts; 5 principais + 3 opcionais (04_d, 04_s, d_x) |
| Costuras globais | os dois lados de cada ponte coincidem (`origem*64 + costura_local`); largura 96, vão 704 |
| Ilhas | sem sobreposição entre as 9 |
| `dungeon_identity.gd` ACCESS | sha idêntico ao snapshot; D1=1 chave, D2=2, D3=3, **D4 `requires_key=false`** (a quantidade 4 não cria trava) |
| Bloqueio do chefe por "4/4 dungeons" | **não existe** no checkout (busca em `world/*.gd`); nenhuma regra nova foi adicionada |

Conclusão: a topologia, as posições locais, as pontes e as regras de acesso do pacote já estavam no checkout. Não há divergência de gameplay a registrar. Nenhum layout, colisão, entrada ou ponte foi movido.

## 2. Alteração feita (única)

`world/world_map.gd`: `s_santuario.profile` `04_travessia` → `01_ilha` (commit `5da8571f`).
Motivo: o mockup pede Santuário em ciano/azul frio discreto, sem corrupção; ele herdava o perfil roxo/corrompido da Travessia. É só um dado (perfil aprovado já existente). Layout, pedestal de cura, ponte e acesso inalterados.
Limite: o resultado é azul frio, não o teal-verde do mockup. Um perfil próprio exigiria criar um `.tres` novo (via MCP) e **decisão artística**; fica como pendência.

## 3. Validações executadas

| Verificação | Resultado |
|---|---|
| Auditoria do pacote (74 itens) | PASSOU |
| `validate.ps1 -Mode Quick` com `test_environment`, `test_world_bridges`, `test_world_encounters`, `test_world_entrances` | **59/59 PASSARAM**; lint de `world_map.gd` 0 → 0; sem erro de motor |
| Cenários em janela real, um Godot por vez (pico de uso ≈ 1 GB, mínimo livre ≈ 1,0 GB) | `world_region_d_desafio`, `_s_santuario` (antes e depois da troca), `_x_segredo`: rodaram, 2 PNG cada, **sem erro de motor** |
| Cenários 01–06, pontes (`world_bridge_gate_01`), dungeons 1–4, entradas, chefe/portal/tela final | executados nesta frente anterior (ver `art-v03-integration-report.md`), mesma base de código, não repetidos agora; as 01–06 não foram recapturadas após a troca do Santuário (não a afeta) |
| `-Mode Full` / gate G5-G6 | **NÃO EXECUTADO** (baselines ausentes) |

Todos os cenários `world_region_*` aparecem como `NO-BASELINE`: nunca tiveram baseline aprovado. Isso não é regressão.

## 4. Comparação com o mockup

Folha: `D:\Dev\Gamedev\_tools\omdc-mapa-vazio-v03\evidencias\comparacao_mockup_vs_jogo.png` (mockup à esquerda, vistas amplas das 9 regiões à direita).

- Progressão azul (01–02) → roxo (03–04) → vinho (05–06): **corresponde**.
- Fachadas: 02 e 03 (Castelinho) aparecem ao norte da ilha; a aproximação pelo sul está livre. D3 e D4 são vistos nas capturas de entrada já feitas.
- Pontes: oito, de piso contínuo, sem portal entre regiões; portal só na saída da demo (06).
- Santuário: agora frio e distinto; orbe vermelho visível sobre o pedestal. Desafio e Segredo mantêm o roxo da Travessia, como no mockup.
- **Diferenças que continuam:** (a) o mockup é ilustração limpa e clara; no jogo a névoa e o zoom 0,5 das vistas amplas escurecem tudo e escondem props (a legibilidade foi vista nas vistas do jogador, com zoom normal); (b) o mockup tem bordas e volumes decorativos de ilha mais ricos, que o jogo não reproduz (o terreno vem do TileSet); (c) 05 e 06 têm menos "volume" de fachada/ruína que o mockup; (d) a 04 não mostra o poço/ruínas baixas do mockup na vista ampla.
  Essas diferenças pedem decisão artística (novos props, bordas, perfil do Santuário) e **não foram alteradas**, porque exigiriam mover ou criar assets/colisões.
- Não montei um atlas único por justaposição: as vistas amplas têm HUD, névoa e enquadramento variável, e o pacote não pede carregar o mundo inteiro. Os offsets globais ficam disponíveis no JSON para um futuro minimapa.

## 5. Estados

| Item | Implementado | Testado | Aprovação artística | Correção pendente |
|---|---|---|---|---|
| Topologia, pontes, acessos | já presente | sim (auditoria + 59 testes) | n/a | — |
| Santuário em tom frio | sim | cenário + testes | **pendente** | teal-verde do mockup (perfil próprio) |
| Demais diferenças visuais do §4 | não | — | **pendente** | decisão da direção |

## 6. Não executado / limites

Cenários 01–06, pontes, dungeons e chefe não foram refeitos nesta etapa; `-Mode Full`; Android em aparelho; chefe e a ponte sem baseline. O jogo do usuário (The Precinct) e o editor do Godot ficaram abertos o tempo todo; só o Spotify foi fechado para liberar memória.
