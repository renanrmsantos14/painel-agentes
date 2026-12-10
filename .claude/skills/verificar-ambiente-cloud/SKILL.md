---
name: verificar-ambiente-cloud
description: "Verifica o preparo da VM das sessões cloud do Claude Code: hook SessionStart (.claude/hooks/session-start.sh + .claude/settings.json) que roda scripts/cloud-setup.sh (Node 24, pnpm 10, deps, typecheck). Use após mudar esses arquivos, scripts/testa-cloud-setup.sh, o .gitignore de .claude/, package.json, pnpm-lock.yaml, pnpm-workspace.yaml, as versões do release.yml ou a seção 'Ambiente cloud' do CLAUDE.md."
---
# Verificar ambiente cloud

## Cobre
- `scripts/cloud-setup.sh`: Node 24 pelo nvm (o da imagem em `/opt/nvm` ou um novo em `~/.nvm`), PATH no `$CLAUDE_ENV_FILE`, pnpm 10 pelo corepack, `pnpm install --frozen-lockfile`, termina com `pnpm exec tsc --noEmit`. Versões iguais às do `.github/workflows/release.yml`; se o CI mudar, mude o script.
- `.claude/hooks/session-start.sh` + `.claude/settings.json` (SessionStart, matcher `startup|resume`, timeout 600 s): roda o setup só com `CLAUDE_CODE_REMOTE=true`, log em `/tmp/cloud-setup.log` (`CLOUD_SETUP_LOG` troca o caminho nos testes), nunca bloqueia a sessão.
- `.gitignore`: `.claude/*` com exceções `skills/`, `hooks/`, `settings.json`, `launch.json`. `.gitattributes`: `*.sh` com LF.
- Fora do alcance: Rust/Tauri (`src-tauri/`) não é preparado na VM (precisa de WebKitGTK, libsoup, GTK).

## Roteiro A — Linux local, HOME limpo (antes do PR)
1. `free -m`: abaixo de ~4 GB disponíveis, pare.
2. Arquivos novos: `git add -N <arquivos>`. Na raiz: `bash scripts/testa-cloud-setup.sh` (5–15 min; baixa nvm, Node 24 e as dependências em `/tmp/cloud-painelagentes/`).
3. Esperado:
   - `run1 exit=0 | [cloud-setup] Pronto. Typecheck ok. ...` e `run2 exit=0 | ...Pronto...` (idempotente).
   - `linhas cloud-setup no .bashrc: 1` e no `.profile: 1` (não duplica).
   - `hook exit=0 | última linha: [cloud-setup] Pronto. ...`; `env file: export PATH=".../v24.x/bin:$PATH"` (uma linha); `shell novo com env file: v24.x`.
   - `sem CLAUDE_CODE_REMOTE exit=0 | saída: 0 bytes`.
   - `falha forçada exit=0 | [cloud-setup] FALHOU (exit 3)...`.
4. Limpe: `rm -rf /tmp/cloud-painelagentes`.

## Roteiro B — sessão cloud nova (só depois do merge na `master`)
Abra no ambiente "Padrão" com `baseBranch: "origin/master"`, sem rodar o setup à mão:
- `/tmp/cloud-setup.done` não existe neste projeto; a prova é `/tmp/cloud-setup.log` terminar em `[cloud-setup] Pronto.` sem `FALHOU`, com uma única execução (`grep -c 'Node v' /tmp/cloud-setup.log` → 1).
- `node -v` → v24 e `pnpm -v` → 10.x sem ajuste manual.
- `setsid pnpm vite > /tmp/vite.log 2>&1 &` e `curl -s localhost:45213 | grep -c '<div id="root"'` → 1; pare com `kill -- -<PGID>`.
- Se `/opt/nvm` faltar ou o nodejs.org estiver bloqueado, o log mostra `FALHOU` com a etapa: corrija o script, não a VM.

## Armadilhas conhecidas
- `pnpm dev` é só Windows (`netstat`, PowerShell, `taskkill`, `tauri dev`): na VM use `pnpm vite`.
- Fora do Tauri a tela lê `public/mock-*.json`, gerados pelo `.exe --dump` e fora do Git: sem eles abre vazia com aviso de erro.
- `pnpm-workspace.yaml` tem `allowBuilds: esbuild` sem valor decidido; o pnpm 10 ignora a chave e o install passa.
- Nunca rode `pnpm build` ou `pnpm release` na VM: sobem a versão e publicam.

## Evidência obrigatória
- Saída do roteiro A colada no PR (ou em `.verificacao/<data>-<branch>/cloud-setup.log`).
- Relatório do roteiro B, quando houver.
