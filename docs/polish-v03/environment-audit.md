# Auditoria ambiental do Mundo do Vazio (Polish V0.3) — SOMENTE AUDITORIA

Nada foi alterado: nem geometria, nem progressão, nem colisões, nem arte. A direção artística da nova composição será
validada à parte antes de qualquer implementação.

Evidências em `docs/polish-v03/evidence/environment/`:
`*_player_view.png` / `*_island_view.png` (uma por região, capturas reais do jogo em 960×540),
`polish_env_player_view_sheet.png`, `polish_env_island_view_sheet.png` (as nove regiões lado a lado) e
`schematic_map_from_layouts.png` (visão geral **esquemática** desenhada a partir das plantas ASCII; não é uma captura do jogo).
Limitação: as regiões são cenas separadas ligadas por pontes — **não existe uma visão única do mapa inteiro** no jogo.

## Números medidos (plantas `world/layouts/*.txt`; 1 célula = 64 px)
| Região | Tamanho (células) | Chão aberto | Paredes `#` | Marcadores (props/pedestais/entradas) | Decoração de corrupção |
|---|---|---|---|---|---|
| 01 Despertar | 16×12 | 155 | 8 | 11 | **nenhuma** (`corruption = 0`) |
| 02 Primeiro Contato | 20×15 | 260 | 9 | 14 | densidade 0,7 × corrupção 0,12 |
| 03 Descoberta | 19×17 | 282 | 0 | 22 | corrupção 0,32 |
| 04 Travessia | 20×16 | 265 | 18 | 20 | corrupção 0,52 |
| 05 Corrupção | 22×18 | 313 | 48 | 18 | corrupção 0,76 |
| 06 Encontro (chefe) | 24×19 | 428 | 0 | 10 | corrupção 0,95 |
| D Desafio / S Santuário / X Segredo | 13×10 / 12×11 / 4×5 | 97 / 113 / 13 | 4 / 0 / 0 | 12 / 1 / 1 | herda 03 |

A área jogável de cada região cabe em ~1000–1500 px de largura: uma tela e meia de jogo. Média de ~14 células de chão aberto
por marcador na rota principal; a região 06 tem 428 células e 10 marcadores.

## Achados
1. **Região 01 é um campo vazio.** O perfil pede `decor_density 0,5` com props `roots`, mas `CorruptionDecor.build` sai cedo
   quando `corruption <= 0`: **nenhum** sprite de decoração é desenhado. A captura mostra chão azul uniforme + luz do
   jogador. É a primeira impressão do jogador (e o primeiro minuto do playtest).
2. **Poucos tipos e pouca variedade.** `CorruptionDecor.KINDS` tem 9 tipos, cada um com **um** arquivo por região (fissura tem
   dois). Escolha por hash + espelhamento + jitter de ±12 px: a repetição aparece rápido (mesma raiz/placa hexagonal várias
   vezes na tela). Há `arvore_folhagem_nova.png` em todas as pastas (128×224) que **nunca é referenciada**, e o tipo `tree`
   (`arvore_original`, peso 0,12) não está na lista de props de nenhum perfil: **não há árvores em lugar nenhum**.
3. **Distribuição uniforme, sem agrupamento.** A decoração é espalhada célula a célula, sem clusters, sem "manchas" nem
   clareiras; não há hierarquia (grande/médio/pequeno) nem aproximação do que é importante.
4. **Silhuetas geométricas.** As ilhas são octógonos simétricos sobre grade (esquema acima) com pontes retas; a 06 (chefe) é
   um octógono liso quase sem obstáculos. Fora da ilha, a névoa é um padrão de nuvem único e contínuo (boa atmosfera, mas igual
   em todas as regiões, só muda a cor).
5. **Áreas de combate = retângulos abertos.** Os poucos obstáculos são blocos `###` 3×3 idênticos (04, 05) sem cobertura
   orgânica; a 03 e a 06 não têm paredes. Pouco "espaço negativo" intencional: tudo é aberto, então nada guia o olhar nem cria
   posição tática legível.
6. **Pontos focais fracos.** Um marco por região (castelinho/porta/ponte) e, agora, os versos de carta dos pedestais; fora
   deles nada chama o olhar. A ponte é o elemento mais legível de cada captura.
7. **Progressão da corrupção: boa na cor, fraca na forma.** A paleta azul → violeta → vinho é contínua e legível; a
   corrupção entra por tint + decoração, mas a mudança de **forma** (silhueta, densidade de obstáculos, raízes invadindo
   caminhos) é pequena entre 03 e 06; o salto visível 04→05 vem só da cor.
8. **Legibilidade: ok no combate** (luz do jogador, névoa reduz a 50% com inimigos por perto), mas o chão da 05/06 tem
   contraste baixo entre piso, hexágonos e raízes (tudo vinho).
9. **Conexão com as dungeons.** As três identidades (Castelinho, Alçapão, Fortaleza) aparecem como fachadas isoladas; não há
   trilha, vegetação ou desgaste que leve o olhar da fachada à ponte, nem eco visual do exterior no interior além do tileset.
10. **Assets aprovados:** o pacote de corrupção V02 (11 peças × 6 regiões) é usado em ~80% (9 de 11); sobram a árvore nova e
    a árvore original sem uso. Tilesets/props de `assets/environment/` (vegetation, propsandbuildings) praticamente só
    aparecem nas dungeons e no Lobby.

**Diretriz registrada (direção):** intensidade da corrupção e densidade de vegetação/decoração devem ser eixos independentes; região sem corrupção ≠ região sem elementos ambientais. O gerador **não** foi alterado.

## Viabilidade de uma ferramenta semiprocedural no editor do Godot
**Viável e de baixo risco**, porque o desenho já é totalmente "dado + gerador determinístico" e puramente visual:
- **Base já existente:** `CorruptionDecor` (seed determinística, teto de 480 instâncias, bloqueios por camada, raio livre de 72 px
  em torno de props/portas, células proibidas das pontes). A ferramenta seria uma evolução dele, não um sistema novo.
- **Proposta mínima:** (a) `DecorCluster` (Resource): grupo reutilizável de peças com deslocamentos, espelhamento e pesos
  ("moita de raízes", "clareira de nódulos", "tronco + flores"); (b) camadas de **intenção** por região via diretivas do layout
  (ex.: `zone <char> <cluster> <densidade>`), pintadas no mesmo ASCII que já define o mapa; (c) um `@tool` `DecorBrush` que
  pré-visualiza no editor, com semente por zona; (d) **edição manual preservada**: posições travadas/ajustadas gravadas em
  um `decor_overrides.json` por região (aplicado por cima do gerado), e "regenerar" nunca apaga o que foi travado.
- **Respeita o que não pode mudar:** continua sem colisão, sem Area e sem tocar nas camadas de obstáculo; usa a lista de
  proibições existente; não altera geometria, progressão nem encontros.
- **Custos/riscos:** (1) mais variantes por tipo exigem **arte nova** (pedido à direção de arte), o código sozinho não resolve a
  repetição; (2) desempenho mobile: manter o teto de instâncias e preferir sprites atlasados; (3) determinismo: baselines
  visuais dessas regiões passam a mudar (revisão humana); (4) árvores/arcos mexem em oclusão (y-sort) e exigem teste
  de legibilidade no combate.
- **Não recomendado agora:** reconstruir mapas, mudar silhuetas das ilhas (isso é geometria/colisão → aprovação).

## Perguntas para a direção artística (antes de qualquer implementação)
1. A região 01 deve receber decoração própria (vegetação "ainda sadia") em vez de corrupção 0?
2. Preferência de linguagem para os agrupamentos: clareiras com bordas densas, ou trilhas guiando às pontes/entradas?
3. As árvores (original/nova) entram? Em quais regiões e com que densidade máxima?
4. Silhuetas de ilha: aceitamos propor novas bordas (geometria → exige aprovação à parte)?
5. Quanta variação extra de arte (peças novas) está prevista na produção?
