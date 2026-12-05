# M1 — Playtest final (roteiro curto)

Cena: `levels/_test/playgroundMapPres.tscn` (F6) · mouse e teclado · branch `demo/m1-combat-aim`. Marque OK / ajustar / reprovar e anote o que sentiu.
Vídeos de referência: `D:\Dev\Gamedev\_tools\omdc-evidence\m1f_*.mp4` (têm áudio) e as pranchas `m1f_orbit_sheet.png`, `m1f_crosshair_sizes.png`.

1. **Crosshair**
   - [ ] Ao jogar, o cursor do Windows some e aparece a cruz branca com contorno escuro exatamente na ponta do mouse (clique em algo pequeno para conferir o centro).
   - [ ] Tamanho e leitura bons no seu monitor? (se pequena/grande demais, diga: o tamanho é `GAP`/`ARM` em `aim_crosshair.gd`.)
   - [ ] Esc (pausa), tela de morte e o botão "Comprar": volta o cursor normal. Ao retomar, volta a cruz.
   - [ ] Conversa com a Lilia (lobby, tecla E): cursor normal durante o diálogo; a cruz volta depois.
2. **Carta orbital**
   - [ ] Mire para cima: a carta passa **atrás** da cabeça, parcialmente escondida. Para baixo: **à frente** do corpo.
   - [ ] Gire o mouse em volta do personagem: a carta continua sempre em pé; a troca frente/trás acontece nas laterais, sem "pulo".
   - [ ] Os raios 14 × 10 agradam? Ajuste em `Player` (Inspector, grupo **Card orbit**): `card_orbit_radius_x/y`, `card_orbit_center_offset`. O tiro não muda de origem nem de direção.
3. **Som de tiro**
   - [ ] Cada tiro toca o som antigo (`magicshoot`), na hora em que o projétil sai. Segurando o botão, um som por tiro, sem duplicar.
   - [ ] Encostado numa parede mirando nela (tiro bloqueado): **sem** som e sem gastar carta.
   - [ ] Volume bom? Sons dos inimigos iguais aos de antes?
4. **Paredes e quinas** (encoste, vá a quinas, atire de todos os lados)
   - [ ] Nenhum tiro nasce do outro lado nem morre "no nascimento" sem motivo; o bloqueio junto à parede é previsível e não gasta carta.
   - [ ] Algum caso estranho? Anote onde (cena/posição) e, se puder, grave um vídeo curto.
5. **Impactos**
   - [ ] Acertar o Eye: faíscas na cor do elemento + brancas, o Eye pisca em branco e toca o som de dano dele. Acertar parede: poeira cinza menor.
   - [ ] Estão bons, exagerados ou tímidos? Quer um som de impacto? (candidatos: `hit`, `strongimpact`, `punch`, `tentaclehit`, `har_impact_on_ground`).
6. **Nada mudou** (confirme que continua igual): cadência 0,5 s, andar e atirar, mira com a câmera suave, Eye, tiros comuns se atravessando, ataque bloqueado em pausa e diálogo.
