# M1 — Combat 2.0: roteiro de playtest manual

Para você (humano) validar no Godot. O agente **não** declara nada abaixo como aprovado: são itens de avaliação visual e de "feeling".
Marque cada item (OK / ajustar / reprovar) e anote o que sentiu. Nada aqui altera baselines.

## Preparação
1. Abra o projeto no Godot 4.7.2 (branch `demo/m1-combat-aim`).
2. Cena de teste de combate: `levels/_test/playgroundMapPres.tscn` (F6). Para o mundo normal: F5 (landing → lobby).
3. Use **mouse e teclado**. Deck inicial já tem o Tiro Básico (infinito) e cartas especiais ao comprar (Q).

## Controles (PC)
| Ação | Tecla |
|------|-------|
| Mover | WASD (A/D/W/S) |
| Atirar | botão esquerdo do mouse (ou Espaço), **segurar = rajada contínua** |
| Mirar | posição do cursor (cruz branca) |
| Trocar carta | 1 / 2 / 3 |
| Esquiva | botão direito (ou Shift) |
| Comprar cartas | Q · Interagir: E |

## Checklist

### A. Mira 360° e carta orbital (D-34)
- [ ] A carta orbita a cabeça e **fica sempre em pé** enquanto você gira o mouse em volta (inclusive para cima e para baixo).
- [ ] Ela pode sobrepor o corpo/cabeça sem incomodar? Quando mira para cima ela vai para trás do personagem: parece certo?
- [ ] A carta é legível o suficiente (é um placeholder pequeno desenhado em código; a arte real é do M3)?
- [ ] O tiro sai exatamente na direção do cursor (teste 8 direções + diagonais, perto e longe do personagem).
- [ ] O corpo do personagem vira para a esquerda/direita acompanhando a mira, sem ficar "piscando" entre os lados ao atirar em linha reta.

### B. Atirar e andar (D-04, movimento livre)
- [ ] Segurar o botão dispara continuamente no ritmo (0,5 s) sem soltar para disparar de novo.
- [ ] Andar e atirar ao mesmo tempo funciona sem travar o movimento; o personagem não "congela" ao atirar.
- [ ] **Cadência igual em todas as direções (D-31):** atire para a direita e para a esquerda segurando o botão; o ritmo deve ser o mesmo.

### C. Câmera suave e mira (D-33)
- [ ] Ande em linha reta com o cursor parado e atire. O tiro vai para onde está o cursor **na tela**, mesmo com a câmera atrasada?
- [ ] Note: com o cursor parado e o personagem andando, o ângulo da mira muda um pouco porque o personagem se desloca na tela
      (a câmera suave fica atrás). Isso é a posição real do cursor em relação ao personagem. Se incomodar, diga: a alternativa é reduzir/desligar a suavização da câmera.
- [ ] A suavização da câmera continua agradável (nada mudou nela).

### D. Paredes (D-06 revisada)
- [ ] Atire contra uma parede a uma distância média: o tiro sai e some na parede (efeito de impacto).
- [ ] Encoste no personagem na parede e atire nela: o tiro **não** sai e **não gasta carta** (faíscas cinzas de "falha").
- [ ] Atire para longe de uma parede estando encostado nela: sai normalmente.
- [ ] Algum tiro "atravessou" a parede ou nasceu do outro lado? (anote onde)

### E. Projéteis não se anulam mais (D-32)
- [ ] Contra o Eye (olho): fique de frente e atire. Seus tiros atravessam os tiros dele e o acertam; os dele ainda machucam você.
- [ ] O Eye morre com 3 acertos do Tiro Básico, como antes.
- [ ] Contra o Monstro-Salsicha (se acessível): os tiros dele também atravessam os seus.
- [ ] Cartas especiais (Terra, Água, Ar, Fogo, Duplo): todas atiram na direção do mouse e gastam uso; ao acabar, volta o Tiro Básico.

### F. Interface e cliques (efeito do `mouse_filter` da InteractionUI)
- [ ] Clicar em botões de **diálogo** (Continuar/Cancelar) **não** dispara tiro.
- [ ] Clicar no menu de pausa (Esc) nunca atira.
- [ ] Com o prompt "E - Falar/Abrir" visível, clicar em cima do texto do prompt não atira (comportamento igual ao anterior).
- [ ] Clicar sobre as cartas do HUD (parte inferior) **atira** (é "mundo", as cartas não são botões). Isso incomoda? Se sim, é decisão de design para depois.
- [ ] Barra de vida, chaves, botão "Comprar": nada ficou clicável/bloqueado de forma estranha.

### G. Mobile (não testável aqui)
- [ ] Em aparelho real: o joystick não atira sozinho; o botão "Atacar" atira na direção do movimento (mira por movimento). Mira com joystick direito é futuro.

## O que devolver
Para cada item marcado "ajustar/reprovar": o que viu, onde (cena/posição) e, se possível, um vídeo curto.
Vídeos de referência gerados pelo agente: ver `evidence.md` (pasta `_tools\omdc-evidence`).
