# Godot MCP: persistência no Windows, segurança e dependências

## 1. Problema da correção original

O plugin do marketplace lança `start-server.sh` (bash), que não funciona no Windows. A correção feita no cache
(`.mcp.json` → `node …/mcp-server/dist/index.js`, backup `.mcp.json.bak`) mora em
`~/.claude/plugins/cache/godot-mcp/…/dd8d105e36f7/` e **é apagada** por atualização/limpeza do plugin.
Além disso o `start-server.sh` roda `npm install` sozinho se achar `package.json` mais novo que `dist/`.

## 2. Solução persistente (implementada)

1. Cópia estável e fixada do servidor (commit `dd8d105…`) em `<TOOLS>\godot-mcp\`:
   - `server-0.1.0-dd8d105` — original, **só dependências de produção** via `npm ci --omit=dev --ignore-scripts`.
   - `server-0.1.0-dd8d105-deps1` — **ativo**: lockfile atualizado (ver §4). `…-deps1.SHA256SUMS` lista os hashes
     de `src/`, `dist/`, `package*.json`.
2. Registro em escopo de usuário (vale para qualquer projeto):
   ```
   claude mcp add --scope user godot -e GODOT_MCP_PORT=6505 -e GODOT_MCP_HOST=127.0.0.1 -- node \
     <TOOLS>/godot-mcp/server-0.1.0-dd8d105-deps1/dist/index.js
   ```
   `GODOT_MCP_HOST=127.0.0.1` evita que `localhost` resolva para `::1` (o listener agora é só IPv4 loopback).
3. Sem duplicata: `~/.claude/settings.json` → `"godot-mcp@godot-mcp": false`. O plugin continua instalado
   (cache e marketplace intactos); `claude mcp list` mostrará `godot` e **não** mais `plugin:godot-mcp:godot-mcp`.
4. Versão fixada: nenhum `npm install` automático; atualizar = criar nova pasta versionada e re-registrar.

> Efeito só na **próxima** sessão do Claude Code. A sessão que fez a migração ainda usa o servidor do plugin.
> Para conferir: `claude mcp list` (esperado: `godot: … ✔ Connected`) e `claude mcp get godot`.

### Rollback

| Quero voltar para… | Comandos |
|---|---|
| Servidor original fixado (deps antigas) | `claude mcp remove godot -s user` e repetir o `add` apontando para `server-0.1.0-dd8d105` |
| Plugin do marketplace | `claude mcp remove godot -s user`; em `~/.claude/settings.json` voltar `"godot-mcp@godot-mcp": true` (cópias em `_backups\claude-config-pre-fase0-20261202\`). O `.mcp.json` corrigido ainda está no cache enquanto não houver update |
| Config exatamente como antes | copiar `claude.json`, `settings.json`, `installed_plugins.json` de `_backups\claude-config-pre-fase0-20261202\` para `~\` e `~\.claude\` (fechar o Claude Code antes) |

## 3. Segurança do canal Godot ↔ MCP

**Achado (alto):** `tcp_server.listen(PORT)` sem endereço escuta em **todas as interfaces**. Confirmado antes
da correção: `TCP 0.0.0.0:6505 LISTENING` e `[::]:6505`. O protocolo não tem autenticação e as ferramentas
criam/editam scripts GDScript e executam o jogo ⇒ qualquer host alcançável na porta teria execução de código no editor.

**Correção:** `addons/godot_mcp/plugin.gd` → `listen(PORT, "127.0.0.1")`. Prova (testbed, porta 6599):
`TCP 127.0.0.1:6599 LISTENING` apenas; servidor fixado conectou e listou 126 ferramentas.

**Pendente (ação do usuário):** o editor aberto carregou o código antigo. **Autenticação local já implementada** — ver [mcp-auth.md](mcp-auth.md) (ativação em 2 comandos). Fechar o Godot, ativar, reabrir e verificar:
```powershell
netstat -ano | findstr ":6505"     # esperado: SOMENTE 127.0.0.1:6505 (LISTENING) + conexões 127.0.0.1
```
Se aparecer `0.0.0.0:6505` ou `[::]:6505`, o editor ainda roda o código antigo.

**Risco residual (médio; mitigado pela autenticação quando ativada — `Origin` não é validável em GDScript, provado em mcp-auth.md):** mesmo em loopback, uma página web aberta no navegador pode abrir
`ws://127.0.0.1:6505` (WebSocket não tem same-origin policy) e falar com o editor. O addon não valida `Origin`
nem usa token. Mitigação recomendada (não aplicada — exige mudar protocolo dos dois lados): token compartilhado
no handshake e rejeição de `Origin` presente. Enquanto isso: **fechar o editor ou desabilitar o plugin
`godot_mcp` quando não estiver usando o MCP**, e não navegar em sites não confiáveis com o editor aberto.

O addon `godot_mcp` está **não rastreado** pelo git: se o repositório for reclonado, o patch de loopback se perde.
Cópia de referência do addon corrigido: use `addons/godot_mcp/plugin.gd` atual (diff de 3 linhas vs. marketplace).

## 4. npm audit (30 vulnerabilidades)

Ambiente isolado: `_tools\godot-mcp\_sandbox\{baseline,upgrade}`. Nada foi aplicado ao servidor em uso antes de validar.

| Etapa | Total | Crítica | Alta | Moderada | Baixa | Produção |
|---|---|---|---|---|---|---|
| Original (lockfile do plugin) | 30 | 4 | 20 | 5 | 1 | 14 |
| `npm audit fix` (sem `--force`) | **8** | 0 | 1 | 7 | 0 | **1** |

Por que o risco real já era baixo: o servidor roda por **stdio** (sem HTTP exposto); as vulnerabilidades de
`hono`, `express-rate-limit`, `body-parser`, `path-to-regexp`, `proxy-addr` vêm do SDK MCP para o transporte HTTP
que este uso não ativa; as 4 críticas eram `vitest`, `@vitest/coverage-v8` (dev), `cross-spawn` e `proxy-addr`.
`ws` (cliente do WebSocket do Godot) é a única dependência exposta de fato.

Atualizações aplicadas (lockfile): SDK 1.26.0 → 1.32.2, `ws` 8.19.0 → 8.23.1, `cross-spawn` → 7.1.2, `hono` → 4.13.23,
`body-parser` → 2.4.0, `express-rate-limit` → 8.7.5, entre outras transitivas (todas dentro do semver).

Validação de compatibilidade (servidor Node × SDK × addon):
- `tsc --noEmit` limpo; **vitest 790 aprovados / 5 todo / 1 skip — idêntico ao baseline**.
- Smoke test real (`scripts/smoke.mjs`): 126 ferramentas, `get_project_info` retorna o projeto, contra editor vivo
  e contra editor headless do testbed (protocolo do addon inalterado — só o servidor mudou).

Restam 8 (aceitos, documentados):
- `zod` **alta** (consumo de memória com coleções enormes e restritas): correção só na 4.x (salto maior; exigiria
  trocar `zod-to-json-schema` e retestar o schema de 126 ferramentas). A entrada vem do próprio Claude Code local
  (confiável) ⇒ risco prático baixo. **Reavaliar** quando o upstream migrar para zod 4.
- 7 moderadas em ferramentas de lint de **desenvolvimento** (`typescript-eslint` ×5, `minimatch`): não existem no
  servidor em uso (`npm ci --omit=dev`).

Nunca foi usado `npm audit fix --force`.
