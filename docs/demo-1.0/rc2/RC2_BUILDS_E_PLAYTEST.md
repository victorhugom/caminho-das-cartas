# RC2 — builds, commits e checklist do 2º playtest

## Identificação
- Branch `release/demo-1.0-rc2` (local, sem push). Commits: `5ccd6280` (spawn/semiaberto/P0), `a245ad65` (tiro/parede), teste de velocidades, `c6dde7ae` (Y-sort), `b45bcc67` (camada de arte), `0a471e86` (props), `0af10040` (HUD), `8d0d5b1e` (áudio), `d6cea601` (docs).
- Validação: suíte completa 940 casos, 0 falhas (209 órfãos, pré-existente); `check_export -Boot` PASS (WORLD_SMOKE 9, REGION_SMOKE 9, sem arquivo de dev no pacote).
- Piloto de rota em janela: NÃO reexecutado após o HUD (último: 75/80 só com as falhas pré-existentes documentadas).
- **Desktop:** `D:\Dev\Gamedev\_tools\omdc-export\demo-1.0-rc2\` (`Jogar.bat`) — PCK de `git archive HEAD` limpo, SHA256 `6dd53755…0a18`.
- **APK:** `D:\Dev\Gamedev\_tools\omdc-export\O-Misterio-das-Cartas-Demo1.0-RC2.apk`, SHA256 `b6ff585d…af74`. Exportado da árvore de trabalho (inclui o `lobby.tscn` modificado pelo editor, zoom 2.5 removido) — **não é de commit limpo**; testado só por export, NÃO EXECUTADO em aparelho.

## Checklist do 2º playtest (marcar à mão)
1. Região 01→02: ao chegar já há inimigos; lutar/ignorar/fugir são opções; nada fecha.
2. Dungeon I: pegar carta de fogo + chave, sair, voltar ao mapa externo: a porta da região 03 (`02_03`) abre sem exigir limpar tudo? Inimigos mortos continuam mortos?
3. Porta trancada mostra "precisa de N chave(s)". Rota até a 05; ponte `05_06` só com 5 chaves.
4. Carta de água (1ª descoberta): som mágico no instante do flash; descobertas seguintes idem; carta já conhecida = só aviso, sem som de reveal.
5. Tiro colado nas paredes da Dungeon I (todas as direções livres disparam; contra a parede há impacto).
6. Velocidade dos inimigos da Dungeon I: algum ainda parece exagerado? Qual e onde? (não reproduzido por medição)
7. Profundidade: passar por trás de paredes/árvores/ruínas/portas; Monstro, projéteis, cartas orbitais.
8. Props do mapa externo: sobreposição, flutuando, bloqueando passagem.
9. HUD: retrato+vida no topo esquerdo, mana à esquerda da mão crescendo com desbloqueios, munição embaixo da mão, ultimate à direita; transformação em Monstro; várias resoluções; toque no Android.
10. Editor: abrir `levels/world/art/art_02_primeiro_contato.tscn`, ver a planta, colocar/mover/apagar um prop, salvar, rodar o jogo e ver no lugar.
11. Ondas extras: ritmo, justiça (nada nasce em cima), sem softlock; desempenho.
- Ajuste final: lobby preservado com camera_zoom 2.5 (o diff restante era só reserialização/regressão; cópia em backups/editor-reserialization-2026-12-14). Desktop e APK passam a sair do MESMO commit limpo (ver seção abaixo).
