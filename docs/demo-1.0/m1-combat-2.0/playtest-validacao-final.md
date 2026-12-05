# M1 — Checklist final de validação manual (2026-12-04)

Para você (humano). **Nada aqui foi alterado antes do seu feedback** (crosshair, órbita 14×10, profundidade, impactos, som, paredes e tiros paralelos estão como no gate final). O agente não declara nada abaixo como aprovado. Marque OK / ajustar / reprovar e anote o que viu.

## Onde testar
| O que | Onde |
|---|---|
| Crosshair, mira, órbita, profundidade, game feel, som de tiro | `levels/_test/playgroundMapPres.tscn` (F6): só piso + Player |
| Paredes, quinas, tiros paralelos, impactos em inimigo | mundo real: F5 → landing → lobby (paredes) → porta → mapa com Eyes. O playground **não** tem paredes nem inimigos |
Controles: WASD · botão esquerdo/Espaço atira (segurar = rajada) · botão direito/Shift esquiva · 1/2/3 troca carta · Esc pausa · Q compra.

## Checklist
| # | Foco | Como testar | O que observar (resultado esperado) |
|---|---|---|---|
| 1 | **Crosshair** | mexa o mouse em toda a tela, também nas bordas; teste janela e tela cheia | cruz branca de contorno escuro, pequena e legível; o centro bate com o ponto do cursor; sem 2 cursores; com Esc ou diálogo aparece o cursor normal e a cruz some; volta ao retomar |
| 2 | **Precisão da mira** | atire em alvos fixos (Eye, parede marcada) nas 8 direções e diagonais, perto e longe; depois andando | o tiro vai exatamente para o centro da cruz; andando, o ângulo muda um pouco por causa da câmera suave (esperado, D-33) — avalie se incomoda |
| 3 | **Órbita 14×10** | gire o mouse devagar em volta do personagem | a carta fica sempre em pé, elíptica (mais larga que alta), sem tremor; raio horizontal/vertical agrada? (ajuste: Inspector do Player → *Card orbit*) |
| 4 | **Profundidade** | gire lentamente: cima, baixo, diagonais | cima = atrás da cabeça (parcialmente escondida); baixo = à frente; troca nos lados sem "pulo"; o Player continua ordenado normalmente em relação a inimigos/paredes |
| 5 | **Game feel dos disparos** | rajada contínua, andar + atirar, atirar parado | cadência 0,5 s constante; sem travar o movimento; recuo da carta e flash perceptíveis sem exagero |
| 6 | **Impactos** | atire no Eye e numa parede | inimigo: faíscas coloridas + brancas e flash branco curto no Eye; parede: poeira cinza menor; sem impacto ao expirar; sem tremor de tela; intensidade adequada? |
| 7 | **Som do tiro** | atire isolado e em rajada; clique com pausa; tente atirar encostado numa parede | **um** som por tiro que sai (`magicshoot`), nenhum som em tiro bloqueado/pausa; volume e momento (no clique) agradáveis? |
| 8 | **Candidato `hit` (impacto)** | (a) no editor, dê dois cliques em `assets/sounds/hit.mp3` na aba Sistema de arquivos e ouça; (b) compare com `strongimpact`, `punch`, `tentaclehit`, `har_impact_on_ground` | **nada foi ligado ao jogo.** Diga se `hit.mp3` serve para impactos comuns (inimigo e/ou parede) e qual volume; só então eu o conecto |
| 9 | **Colisões junto às paredes** | encoste e atire na parede; fique a ~5 px; teste quinas e postes; atire para longe da parede | encostado → o tiro não sai e **não gasta carta**; perto → nasce recuado, na frente da parede; nunca atravessa nem nasce do outro lado (anote lugar e direção se acontecer) |
| 10 | **Tiros paralelos às paredes** | encostado numa parede, atire paralelamente (ao longo dela) nos dois sentidos; repita a 2–3 px, 5 px e 10 px; teste logo abaixo de parede alta | informe: (a) quando o tiro **não** sai e você achava que a trajetória estava livre (lugar exato); (b) algum tiro "atravessa". Contexto medido: 0,64 % dos casos de borda (peito dentro do colisor) são bloqueados mesmo com trajetória livre; encostado (< 3 px) 85 % são bloqueados porque o projétil de 6 px sobrepõe a parede — ver `closure.md` §8 |
| 11 | **Preservado** | cadência, 9 HP, Eye morre com 3 acertos, tiros se atravessam, cliques em botões/pausa não atiram | igual ao playtest anterior |

## O que devolver
Para cada item "ajustar/reprovar": o que viu, onde (cena/posição) e, se puder, um vídeo curto. Depois do seu feedback eu proponho os ajustes (um por vez), sem baselines nem merge.
