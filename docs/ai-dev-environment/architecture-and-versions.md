# Arquitetura do ambiente e versões

## Visão geral

```
Claude Code (CLI)
  ├─ MCP "godot" (escopo usuário, stdio)  ──ws://127.0.0.1:6505──►  Godot Editor 4.7.2 (Steam)
  │    <TOOLS>\godot-mcp\server-0.1.0-dd8d105-deps1        └─ addons/godot_mcp (patch: bind 127.0.0.1)
  ├─ Skills/plugins: superpowers, feature-dev, code-review, security-guidance, context7*,
  │    claude-md-management, claude-code-setup, skill-creator, mcp-for-blender
  └─ Shell: tools\check.ps1  ·  tools\run_tests.ps1
                                     │
                                     ▼  robocopy /MIR (cópia descartável)
              <TOOLS>\omdc-testbed  ──►  Godot headless + gdUnit4 (nunca toca no projeto vivo)
```
\* `context7` e `figma` ainda exigem autenticação (não configurada).

Princípios: o projeto vivo só é alterado por edição deliberada; **testes e capturas rodam numa cópia**
(testbed) com `user://` isolado; todo Godot lançado por script tem **timeout**.

## Locais (fora do repositório)

| Caminho | Conteúdo |
|---|---|
| `<TOOLS>\godot-mcp\server-0.1.0-dd8d105` | servidor MCP **original** fixado (rollback) |
| `<TOOLS>\godot-mcp\server-0.1.0-dd8d105-deps1` | servidor MCP **ativo** (dependências atualizadas) + `.SHA256SUMS` |
| `<TOOLS>\godot-mcp\scripts\smoke.mjs` | smoke test do MCP (lista ferramentas, chama `godot_status`) |
| `<TOOLS>\godot-mcp\_sandbox\` | ambientes isolados da análise de dependências |
| `<TOOLS>\gdunit4-v6.2.3\` | zip baixado, código extraído, `addon.SHA256SUMS` |
| `<TOOLS>\omdc-testbed` | cópia descartável para testes/capturas |
| `<TOOLS>\omdc-captures` | capturas dos experimentos da Fase 2 |
| `<BACKUPS>\` | `omdc-pre-fase0-20261202` (projeto) · `claude-config-pre-fase0-20261202` (config) |

## Versões

| Componente | Versão | Origem / fixação |
|---|---|---|
| Godot | 4.7.2.stable.steam.ed1daf0bf | `<GODOT_EXE>` |
| Godot MCP (servidor) | 0.1.0 @ commit `dd8d105e36f7fd39945fa636b9e1945784d9e580` | marketplace `signalcompose/godot-mcp`, cópia estável + lockfile |
| `@modelcontextprotocol/sdk` | 1.32.2 (era 1.26.0) | `package-lock.json` da pasta `-deps1` |
| `ws` | 8.23.1 (era 8.19.0) | idem |
| `zod` | 3.25.76 (sem mudança; correção só na v4, salto maior) | idem |
| Node / npm | 24.14.1 / 11.11.0 | sistema |
| gdUnit4 | **6.2.3** (tag `v6.2.3`, commit `f2e4f8679ebd28e27ef523a4fb7b09e8337bfce9`) | zip sha256 `8fb1a298af110be6d73067af66132bf036049deb6d5929d4a16756e18d2228bb`; a release cita correção para o editor 4.7 |
| gdtoolkit | **4.5.0** (lark 1.2.2, radon 6.0.1, pyyaml 6.0.4) | `uv tool install "gdtoolkit==4.5.0"` (uv 0.13.9) |
| Claude Code | 2.1.334 | — |
| Servidor MCP com autenticação | `server-0.1.0-dd8d105-auth1` (SDK 1.32.2, ws 8.23.1, +`src/auth.ts`) | lockfile + `…auth1.SHA256SUMS` |
| ffmpeg (SSIM/PSNR/mapas de diferença) | 9.0.2 (já instalado) | WinGet, sem dependência nova |
| Movie Maker | do Godot 4.7.2 (`--write-movie`, saída MJPEG `.avi`) | embutido |

## Dependências do projeto (addons)

| Addon | Papel | Observação |
|---|---|---|
| `shaker` | screen shake (autoload `Shaker`) | OK |
| `virtual_joystick` | controle mobile | corrigido para 4.7: `class_name CardGameVirtualJoystick` ([joystick-validation.md](joystick-validation.md)) |
| `safe_resource_loader` | utilitário | — |
| `godot_mcp` | ponte MCP | loopback aplicado; autenticação staged ([mcp-auth.md](mcp-auth.md)); **não rastreado** pelo git |
| `gdUnit4` | testes | novo; **não habilitado como plugin de editor** (a CLI não precisa) — `project.godot` intocado |

## Por que o servidor MCP é "user scope" e o plugin foi desativado

O plugin `godot-mcp` do marketplace aponta para `${CLAUDE_PLUGIN_ROOT}` dentro do cache; a correção do
Windows (trocar `start-server.sh` por `node …/dist/index.js`) vivia só nesse cache e se perde em
atualizações. O servidor agora é registrado com `claude mcp add --scope user godot …` apontando para um
caminho estável, e o plugin foi desabilitado em `~/.claude/settings.json` para não haver dois servidores.
Consequências: as ferramentas passam a se chamar `mcp__godot__*` (antes `mcp__plugin_godot-mcp_godot-mcp__*`)
e os comandos `/godot-mcp:status|debug|setup` deixam de existir (eram wrappers triviais).
