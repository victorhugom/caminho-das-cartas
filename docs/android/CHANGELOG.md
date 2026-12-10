# Changelog — Android Playtest V0.1 (branch `feature/android-playtest`)

Base: `feature/menu-v02` (`7069b6c2`, `1814c677`). Regras de gameplay, economia, progressão e combate **iguais às do PC**.

## Etapa A — cargas (`aab3b3f8`)
- `charges_per_activation` em `CardDefinition` / `AbilityDef` (1 = comportamento clássico). Validado pelo catálogo (1–20).
- Cargas restantes por **unidade** da carta no `RunCardState.charges` (`CardCharges`), nunca no Resource compartilhado.
- Tiro básico: custo 1 mana → **5 disparos**, cooldown **0,5 s** (era 0,45 s), neutro, substituível, mira 360°.
- Perdidas ao sair da mão (troca, desequipar, substituir, remover); não salvas.
- Catálogo do simulador regenerado; testes e o cenário `combat_move_and_shoot` atualizados para 0,5 s / 5 tiros.

## Etapas B/C — toque e HUD
- `TouchAimRouter` (regras multitouch puras), `TouchCombat` (ponte para o Player compartilhado), `TouchControls` (CanvasLayer).
- Analógico flutuante à esquerda (zona morta com rampa). Cada carta da mão = controle de mira (toque prepara, arrasto mira,
  soltar fora do centro dispara uma vez, soltar no centro cancela). Sem botão de tiro básico.
- Botões Pausa, Mesa (embaralhar/inventário), Esquiva, Agir (contextual), Ultimate (contextual), pelas mesmas ações do teclado.
- `TouchLayout` (puro): 16:9, 20:9, 16:10, 4:3, 21:9 e áreas seguras. Cartas 1,25× no canto inferior direito.
- `TouchAimIndicator`: trajetória / fileira de espinhos / ponto no chão, com a cor do elemento.
- `CardWidget`: luzes de carga na moldura (também no PC). `AbilityHud`: disponibilidade considera cargas pagas.
- Menu: alvos 20% maiores em toque; toque na splash; `MenuSettings` não mexe na janela no mobile.
- O mouse emulado do toque não move mais a mira do mouse.

## Etapa D — Android
- `project.godot`: orientação paisagem; `rendering_method.mobile = gl_compatibility` (desktop continua Forward+).
- Modo de gráficos reduzido como padrão inicial no mobile (a escolha salva do jogador vence).
- `tools/android/export_apk.ps1` (editor portátil isolado; não toca nas configurações do seu editor).
- Pacote `com.omdc.misteriodascartas`, `0.1-playtest`, ARM64, API 24+, sem permissões.

## Conhecido (não corrigido de propósito)
Ver `docs/android/android-playtest-v0.1.md` §Limitações.
