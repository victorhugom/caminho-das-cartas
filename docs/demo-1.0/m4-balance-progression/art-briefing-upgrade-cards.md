# Briefing de arte — cartas de upgrade (lote 1)

Para o artista. **Nada aqui foi desenhado nem substituiu arte original.** O jogo usa **marcadores provisórios** até as
ilustrações finais; trocar um marcador é só entregar o PNG com o nome abaixo (nenhum código muda).

## 1. Estado atual (o que cada carta usa hoje)
| Carta | Fundo | Ícone | Situação |
|---|---|---|---|
| **Vitalidade** (`upg_vitality_1`) | `assets/cards/especial/specialcardbg.png` | `assets/cards/neutral/hpicon.png` (original, reaproveitado) | **definitiva para o lote** (protótipo aprovado) |
| **Expansão Arcana** (`upg_arcane_1`) | idem | `neutral/neutralshooticon.png` + tinta azul no mundo | **PROVISÓRIA** — o catálogo marca `is_placeholder_art` e o texto da carta termina com "[arte provisória]" |
| **Agilidade** (`upg_agility_1`) | idem | `neutral/neutralshooticon.png` + tinta verde no mundo | **PROVISÓRIA**, idem |

A carta no mundo (coletável) reaproveita o sprite `Card` do `pickableCard.tscn` com uma **tinta** de cor por carta
(vermelho-rosa / azul / verde); o brilho (`PointLight2D`) já existe na cena. A tinta some quando houver arte própria.

## 2. Especificação técnica (medida nos arquivos originais)
| Item | Valor | Origem da medida |
|---|---|---|
| Ícone da carta | **64 × 64 px**, PNG indexado (paleta), fundo **transparente** | `hpicon.png`, `neutralshooticon.png` |
| Fundo/moldura da carta | **83 × 126 px**, PNG indexado, 5 cores, cantos transparentes | `specialcardbg.png` |
| Área útil do ícone | centro da carta, ~40 × 40 px visíveis no jogo (o ícone de 64 é reduzido a 40) | `card_view.gd` |
| Pixel art | sem anti-aliasing, **sem meios-tons semitransparentes**; escala inteira; filtro "nearest" | padrão do projeto |
| Paleta | **12 cores no máximo** por ícone (o `hpicon` usa 12; o `neutralshooticon` 4) | medida |
| Nome dos arquivos | `assets/cards/especial/upg_arcane_icon.png`, `upg_agility_icon.png` (+ `upg_vitality_icon.png` só se quiserem refazer o `hpicon`) | proposto |
| Formato de entrega | PNG, sem perfil de cor embutido (o Godot gera o `.import`) | padrão |

**Paleta do conjunto "carta especial"** (hex, lidas das cartas existentes): roxo-fundo `#100d35`, ameixa `#4f2045`, malva `#845082`,
lilás-claro `#ce93d7`, verde-neon `#36fb36` (contorno/brilho dos ícones). Cores de destaque de cada ícone devem sair desta família:
- **Vitalidade (referência já existente):** vermelhos `#b0263e`, `#f23535`, `#65163f`; verde `#14883c`/`#36fb36`; amarelo `#dee556`.
- **Expansão Arcana (proposta):** azuis (um escuro, um médio, um claro) + o branco/verde-neon de brilho das cartas de disparo.
- **Agilidade (proposta):** verdes `#14883c` → `#b8ed64` (já usados no `neutralshooticon`) com 1 cor de destaque.

## 3. Conceito de cada ícone (referências nas cartas originais)
- **Expansão Arcana:** uma **esfera azul com brilho** (mesma linguagem da esfera de mana do HUD futuro, fase 4.10; 10 MP = 1 esfera), com um anel/arco de expansão ao redor. Legível em 40 px: forma redonda, 1 reflexo, 1 contorno.
- **Agilidade:** **bota alada** ou **três riscos de vento** curvados; deve se distinguir do ícone de Vento (`air/airshooticon.png`) — preferir bota/asa.
- Ambos: **silhueta legível a 40 px**, contorno de 1 px, no mesmo peso visual do `hpicon` (não maiores nem mais detalhados).

## 4. Moldura "uso único" (opcional, prioridade P2)
As 3 cartas usam hoje o fundo `especial`. Se quiserem distinguir "carta de poder / uso único" das cartas repetíveis:
mesma silhueta **83 × 126**, mesmas **5 cores**, com um detalhe de moldura (cantos dourados). Entregar como
`assets/cards/especial/upg_cardbg.png`; o catálogo troca a constante `_ROWS[...]` (uma linha).

## 5. Animações (provisórias hoje, finais no M6/M8)
- **Hoje (provisória, procedural):** 3 anéis expansivos + 28 faíscas + texto flutuante + o som `powerupupgrade.mp3`, **1,2 s** (`player/upgrades/upgrade_fx.gd`). Cor = a tinta da carta.
- **Final (se desejarem):** sprite sheet horizontal, **quadros de 96 × 96 px**, **8 quadros a 12 fps (≈ 0,67 s)**, uma linha por carta ou uma folha genérica tingida; fundo transparente; nome `upg_awaken_<carta>.png`. O brilho dourado da Salsicha (M5) terá animação **própria** (não reaproveitar).
- **Coração novo (HUD):** hoje reconstrói os corações (1 a mais aparece). Animação de "materializar" = M8.

## 6. O que NÃO fazer
Não substituir `hpicon.png`, `specialcardbg.png` nem `neutralshooticon.png` (são arte original em uso por outras cartas).

## Esferas de mana e orbe (M4.5) — briefing técnico
* **Esfera de mana** (HUD): hoje desenhada em código, 36×36 px de tela (grade de 2 px; raio 8 células). Estados: vazia (contorno azul `#4D85F2`, interior `#080D21`), parcial (núcleo radial em 3 faixas `#EBF7FF`/`#9ED6FF`/`#407AF5`), cheia (preenchimento total + halo discreto + 1 pixel de brilho). Arte final: sprite sheet por estado ou shader radial em pixel art; manter o crescimento **do centro para fora** e a área proporcional à fração (raio ∝ √fração).
* **Nova esfera**: animação de materialização (0,45 s) com um som curto e discreto (hoje usa o som do upgrade).
* **Orbe de mana do mundo**: hoje o sprite da carta tingido de azul a 60 % de escala (marcador). Arte final: orbe 24×24 px com 3–4 quadros de pulsação, coerente com a esfera do HUD.
* Espaço reservado ao lado das esferas para a futura ultimate (`TransformationSlot`, 60 px).
