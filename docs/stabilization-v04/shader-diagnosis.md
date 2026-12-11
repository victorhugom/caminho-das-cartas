# Diagnóstico dos erros de uniforms (SceneShaderGLES3 / CanvasShaderGLES3)

Erro: `Fragment shader active uniforms exceed GL_MAX_FRAGMENT_UNIFORM_VECTORS (261)` seguido de
`shader failed to compile, unable to bind shader`.

## Método (experimentos controlados, emulador Android API 34 x86_64, APKs experimentais só do testbed)
1. **Mesmo APK V0.1, duas GPUs do emulador.** SwiftShader (`-gpu swiftshader_indirect`): erro. GPU do host (`-gpu host`, RTX 3060,
   OpenGL ES 3.1): **0 erros**, jogo roda (`evidence/android_emulator_hostgpu_menu.png`).
2. **Sonda de recursos** (`tools/android/shader_probe`, `export_probe.ps1`): um recurso por vez, linhas `PROBE_BEGIN/END` no logcat
   (`evidence/shader_probe_swiftshader_log.txt`). Resultado em SwiftShader:
   - `SceneShaderGLES3` falha **antes de qualquer conteúdo do projeto** (init do renderer) e em qualquer `MeshInstance3D`.
   - `CanvasShaderGLES3` falha no primeiro quadro (variante padrão), em `PointLight2D` e em **todos** os 10 shaders do projeto,
     inclusive os de 15 linhas (menu_mist) — não só CRT/Stars. Retângulo simples e `CanvasModulate` não geram erro novo.
   - Teste decisivo: um shader de 2 linhas (`COLOR = vec4(1,0,0,1)`) também falha; com SwiftShader **nada é desenhado** (nem o
     retângulo azul de controle); com a GPU do host: azul (controle) + vermelho (shader) corretos, 0 erros.
3. **Projeto mínimo** (`project.godot` de 10 linhas, sem autoloads, sem assets do jogo, mesmo preset Android): reproduz os dois erros
   em SwiftShader. Logo a causa **não está no conteúdo do OMDC**.
4. Ajustes de limites (`max_renderable_lights=8`, `max_lights_per_object=4`) não alteraram nada.

## Conclusão
- **Causa**: o programa padrão do renderer Compatibility (canvas e 3D) do Godot 4.7.2 ultrapassa o limite de 261 vetores de uniform do
  fragment shader do SwiftShader. É limitação **emulador/motor**, reproduzida num projeto vazio. Nenhum shader do jogo (CRT, Stars ou outro) é
  o responsável, e **nenhuma correção nos shaders se justifica por este erro**. Variantes simplificadas para mobile NÃO foram criadas
  (não resolveriam: o erro ocorre sem shaders custom, e a identidade visual fica preservada).
- **Consequência no emulador SwiftShader**: tela cinza/preta (nada é desenhado). Para validar o jogo no emulador use a GPU do host
  (`emulator -gpu host`); resultados são "emulação com GPU de PC", não de celular.
- **Hardware físico: NÃO verificado** (nenhum aparelho disponível). O mínimo do OpenGL ES 3.0 é 224 vetores; GPUs móveis comuns (Adreno,
  Mali-G) reportam ≥ 1024, mas aparelhos antigos/baixos com limite < ~262 poderiam falhar — risco inerente ao Compatibility do Godot,
  não do projeto. Verificação pendente: rodar a sonda (`export_probe.ps1`) num aparelho e ler o logcat; ou consultar
  `GL_MAX_FRAGMENT_UNIFORM_VECTORS` dele. A queda relatada no Android continua **sem causa comprovada** (não se afirma relação).
