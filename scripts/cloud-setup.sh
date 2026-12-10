#!/usr/bin/env bash
# Setup das sessões cloud do Claude Code (claude.ai/code, ambiente "Padrão") para o Painel Agentes.
# Cada sessão cloud roda numa VM Linux própria: este script deixa o frontend (React + Vite + TypeScript)
# pronto para codar, rodar o typecheck e subir no navegador. Quem chama é o hook SessionStart
# (.claude/hooks/session-start.sh), dentro da sessão. Idempotente; nenhum segredo é necessário.
#
# Não prepara o Rust do Tauri (src-tauri/): no Linux ele precisa de WebKitGTK, libsoup e GTK, que o
# setup não instala. Release, assinatura e instalador ficam no GitHub Actions (ver CLAUDE.md, "Ambiente cloud").
set -euo pipefail
cd "$(dirname "$0")/.."

log() { printf '\n[cloud-setup] %s\n' "$*"; }

# Versões do CI (.github/workflows/release.yml)
NODE_MAJOR=24
PNPM_MAJOR=10

# 1. Node 24 (a imagem cloud traz Node 22 em /opt/node22/bin)
node_major() { node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0; }
if [ "$(node_major)" -lt "$NODE_MAJOR" ]; then
  # Usa o nvm que já existir (a imagem cloud traz um em /opt/nvm); senão instala em ~/.nvm.
  for d in "${NVM_DIR:-}" /opt/nvm "$HOME/.nvm"; do
    if [ -n "$d" ] && [ -s "$d/nvm.sh" ]; then export NVM_DIR="$d"; break; fi
  done
  if [ ! -s "${NVM_DIR:-}/nvm.sh" ]; then
    export NVM_DIR="$HOME/.nvm"
    curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | PROFILE=/dev/null bash
  fi
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"
  if ! nvm use "$NODE_MAJOR" >/dev/null 2>&1; then
    log "Instalando Node $NODE_MAJOR (atual: $(node -v 2>/dev/null || echo nenhum))"
    nvm install --no-progress "$NODE_MAJOR" >/dev/null
  fi
  nvm alias default "$NODE_MAJOR" >/dev/null
  # Shells interativos/de login novos: fixa o Node no fim do ~/.bashrc e ~/.profile, trocando a linha anterior.
  NODE_PATH_LINE="export PATH=\"$(dirname "$(nvm which "$NODE_MAJOR")"):\$PATH\"  # cloud-setup: node"
  for rc in "$HOME/.bashrc" "$HOME/.profile"; do
    sed -i '/# cloud-setup: node$/d' "$rc" 2>/dev/null || true
    echo "$NODE_PATH_LINE" >> "$rc"
  done
fi
log "Node $(node -v)"
# O shell da sessão não lê o ~/.bashrc: o PATH do Node vai pelo arquivo de ambiente da sessão.
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  echo "export PATH=\"$(dirname "$(command -v node)"):\$PATH\"" >> "$CLAUDE_ENV_FILE"
fi

# 2. pnpm 10 (o package.json não tem packageManager; o CI usa pnpm 10)
corepack enable
corepack prepare "pnpm@${PNPM_MAJOR}" --activate
log "pnpm $(pnpm -v)"

# 3. Dependências (lockfile congelado, igual ao CI)
pnpm install --frozen-lockfile

# 4. Checagem rápida: se isto falhar, a VM não está pronta
pnpm exec tsc --noEmit
log "Pronto. Typecheck ok. Frontend no navegador: pnpm vite (porta 45213); Rust/Tauri não é preparado nesta VM."
