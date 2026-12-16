# Pontes Suspensas V03 — integração nas oito pontes do Mundo do Vazio

Branch `feature/void-world-bridges-v03` (sobre `feature/void-world-reference`). Sem push; baselines visuais intactos.
**Aprovação visual: pendente (Mateos).**

## Causa da faixa de terreno
`Region._build_terrain` incluía os tiles da ponte (`RegionBridge.tiles_of_path`) na lista de piso do `set_cells_terrain_connect`.
O solver gerava piso, friso e volume de terra sob a madeira, e a colisão/navegação da ponte vinha dessas células.

## Solução
- `Region`: os tiles da ponte **não** entram mais no terreno. Só a fileira da cabeceira (3 tiles) entra no solver para a borda da
  ilha ficar aberta para o tablado (sem friso/colisão de borda na entrada) e é apagada em seguida. Terreno em cache usa a chave nova.
- `BridgeAtlas` (novo): módulos do atlas V03 (`assets/world/bridges/suspensa_v03/`, SHA-256 conferido contra o pacote);
  `curve_for`/`anchor_for` escolhem curva e ancoragem pelas portas, sem girar nem espelhar sprites.
- `RegionBridge`: arte em blocos 3×3 (ancoragem nas pontas, curva em cada esquina, retas no meio; sobra de 1–2 tiles = janelas do
  mesmo módulo, sem esticar pixel). Filtro Nearest; importação sem perdas e sem mipmaps (`.import` gerado pelo Godot).
- Colisão: paredes laterais estáticas (camada `wall`) a partir da borda do tablado; abertura caminhável de **50 px** (máscara do pacote;
  o tablado tem 60 px geométricos). Pontas abertas para a ilha. Esquinas fechadas por recorte de polígonos (sem sobreposição de retas).
- Nada por quadro foi adicionado: paredes estáticas, ~12–20 sprites por ponte (menos que as centenas de tiles de antes).

## Validação (PC, simulada — hitbox de cápsula ~18×6, não o Maguinho real em aparelho)
- `tests/test_suspended_bridges.gd` (novo): nenhum terreno sob as oito pontes; curvas/ancoragens escolhem o módulo certo; 4 curvas em L;
  caminhada da ilha até além da costura em **cada ponte, nas duas regiões (dois sentidos)**; 16 direções a partir do meio dos trechos
  e do centro de cada esquina não saem do tablado (cobre 01, 02, 03, 04, 05, D).
- Suíte completa: **1007 casos, 0 falhas**. `check.ps1` OK.
- Portão do chefe (05→06) continua fechando (o teste de geometria o abre de propósito).

## Limitações / não validado
- Android/Tab S9 FE: **não medido**. Colisão com o Player real em aparelho e inimigos perseguindo sobre a ponte: não testados;
  a malha de navegação não cobre mais a ponte (inimigos não a seguem).
- Transição de cena pela costura com o jogador real foi coberta pelos testes existentes, não por novo teste de percurso.
- Entrada da P01 em 02 tem um pequeno recorte na borda sul da ilha (herdado da silhueta).
- Capturas: `D:\Dev\Gamedev\_tools\omdc-pontes\out\` (antes/depois, close_horizontal, close_vertical, close_curva_L, close_ancoragem,
  close_maguinho). Composição offline; céu liso na composição, atmosfera real nos closes.
