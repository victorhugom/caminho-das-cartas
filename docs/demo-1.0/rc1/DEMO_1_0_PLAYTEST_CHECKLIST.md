# Checklist de playtest humano — Demo 1.0 RC1
Build: `omdc-export\demo-1.0-rc1\Jogar.bat` (commit `5e5ec111`; reprodutível limpa em `omdc-export-clean`, ver AUDIT). Marque: ✅ ok · ⚠️ problema (anote) · ❌ falha · — não testado. Escalas: dificuldade 1 (fácil)–5 (injusto); ritmo 1 (arrastado)–5 (corrido).

## A. Por região (copie a tabela por região)
Regiões: Menu/Lobby · 01 Despertar · 02 Primeiro Contato · 03 Descoberta · 04 Travessia · (Desafio · Santuário · Segredo) · 05 Corrupção · 06 Encontro/Chefe · Dungeons 1–4 · Final.
| Item | Resultado | Nota/tempo |
|---|---|---|
| Entrei sem travar / sem tela vazia | | |
| Bug (descreva + como reproduzir) | | |
| Problema visual (local: coordenada/print) | | |
| Dificuldade (1–5) | | |
| Ritmo (1–5) e tempo gasto (min) | | |
| Encontro: orçamento de inimigos justo? recompensa clara? | | |
| Chave/porta/ponte funcionou (D2 pede 2 chaves) | | |
| Colisão estranha (personagem preso, atravessa parede) | | |
| Ajuste manual de mapa desejado (props/vegetação/luz) | | |
| Áudio: música/ambiente adequados | | |
| FPS percebido (ok / engasga em ___) | | |

## B. Por sistema
| Sistema | Perguntas | Resultado |
|---|---|---|
| Combate/mira | mira segue o mouse? tiro básico infinito claro? esquiva útil? acerto legível? | |
| Cartas/shuffle | mão de 3 clara? embaralhar (−1 vida) compreensível? cartas fortes/fracas demais? | |
| Mana | 3→10 percebida? regeneração confortável? faltou mana p/ qual carta? | |
| Vida/morte | triângulos legíveis sem número? morte/restart claros? | |
| Ultimate | carregar (12 abates) claro? Q intuitivo? Monstro divertido? retorno ok? | |
| HUD (leque) | leque abre ao passar o mouse sem atrapalhar a mira? munição acima da mão legível? E de interação visível? | |
| Menu/tutorial | primeiros 60 s compreensíveis? | |
| Chefe | telegrafia, fases, dificuldade, duração | |
| Final | tela final e retorno ao início | |
| Narrativa | Lília/Narrador legíveis, ritmo de texto | |
| Interface em resoluções (1080p/tela cheia/janela) | | |
| Performance | FPS mínimo/região, picos, tempo de carregamento | |
| Android (se testar): toque, joystick, HUD, orientação | | |

## C. Qualidade sonora (ouvir com fones)
| Categoria | Pergunta | Nota |
|---|---|---|
| Música menu/Vazio/final | volume, repetição, transição para combate/chefe | |
| SFX jogador/cartas/combate | clareza, fadiga, volume relativo | |
| SFX UI (`ui.unavailable` marcado "precisa de escuta") | audível? | |
| Mixagem geral (Inventário > Áudio) | diálogos/ambiente cobertos? | |
Licenças: ver `AUDIO_LICENSE_INVENTORY.csv` (148 arquivos; **todas NÃO VERIFICADAS**); preencher a coluna "licenca_confirmada_por_Mateos". Nada é substituído automaticamente.

## D. Resumo final
Maior bug · Maior problema visual · Região mais difícil · Região mais lenta · O que mais divertiu · Bloqueadores para fechar a demo · Pronto para entregar? (S/N)
