# Painel Agentes

App desktop Tauri 2: frontend React 19 + Vite + TypeScript em `src/` (pnpm), Rust em `src-tauri/`. Cada push na `master` dispara `.github/workflows/release.yml` (Windows): sobe o PATCH, compila o instalador assinado e publica no GitHub Releases. Nenhum workflow roda em PR.

## Ambiente cloud

- Sessões cloud do Claude Code usam o ambiente "Padrão" de claude.ai/code, sem variável nem segredo. O hook SessionStart (`.claude/hooks/session-start.sh`) roda `scripts/cloud-setup.sh` a cada sessão; saída em `/tmp/cloud-setup.log`. Fora da nuvem o hook não faz nada.
- Roda na VM: Node 24, pnpm 10, `pnpm install --frozen-lockfile` e `pnpm exec tsc --noEmit` (o setup termina com esse typecheck).
- Rust/Tauri não é preparado na VM: `cargo check`, `cargo test` e `cargo clippy` precisam de WebKitGTK, libsoup e GTK, que o setup não instala. Mudança em `src-tauri/` fica "não verificado na nuvem".
- Frontend no navegador: `pnpm vite` (porta 45213, do `devUrl` em `src-tauri/tauri.conf.json`). Não use `pnpm dev` na VM: o wrapper `scripts/dev-restart.mjs` usa `netstat`, PowerShell e `taskkill` e sobe o `tauri dev`. Suba com `setsid pnpm vite > /tmp/vite.log 2>&1 &` e pare pelo grupo (`kill -- -<PGID>`). Fora do Tauri o app lê `public/mock-runs.json` e `public/mock-pending.json`, gerados por `painel-agentes.exe --dump` e fora do Git: sem eles a tela abre vazia, com aviso de erro.
- Não verificável na VM: janela do Tauri, ícone na bandeja, notificações do Windows, autostart, atualização pelo updater, instalador NSIS e os dados reais (chats e repositórios desta máquina).
- Proibido na nuvem: `pnpm build` (sobe a versão e roda `tauri build`), `pnpm release`, `tauri build`, `tauri signer`, `gh release` e qualquer uso de chave de assinatura (`TAURI_SIGNING_PRIVATE_KEY`). Publicação só pelo CI, no merge na `master`.
- Verificação do preparo: skill `verificar-ambiente-cloud`.
