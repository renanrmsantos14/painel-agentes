#!/usr/bin/env bash
# Setup das sessões cloud do Claude Code (claude.ai/code, ambiente "Padrão") para o Painel Agentes.
# Deixa o frontend (React + Vite + TypeScript) pronto para codar, rodar o typecheck e subir no navegador.
# Quem chama é o hook SessionStart (.claude/hooks/session-start.sh), dentro da sessão. Idempotente, sem segredo.
# Rust/Tauri, release e assinatura ficam fora da VM (ver CLAUDE.md, "Ambiente cloud").
set -euo pipefail
cd "$(dirname "$0")/.."

log() { printf '\n[cloud-setup] %s\n' "$*"; }

# Versões do CI (.github/workflows/release.yml)
NODE_MAJOR=24
PNPM_MAJOR=10

# 1. Node 24 (a imagem cloud traz Node 22 em /opt/node22/bin)
if [ "$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)" -lt "$NODE_MAJOR" ]; then
  # Usa o nvm que já existir (a imagem cloud traz um em /opt/nvm); senão instala em ~/.nvm.
  for d in "${NVM_DIR:-}" /opt/nvm "$HOME/.nvm"; do
    if [ -n "$d" ] && [ -s "$d/nvm.sh" ]; then export NVM_DIR="$d"; break; fi
  done
  if [ ! -s "${NVM_DIR:-}/nvm.sh" ]; then
    export NVM_DIR="$HOME/.nvm"
    # O instalador recusa um NVM_DIR inexistente diferente do padrão dele (ex.: com XDG_CONFIG_HOME definido).
    mkdir -p "$NVM_DIR"
    curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | PROFILE=/dev/null bash
  fi
  # nvm não é seguro com `set -u`; volta no fim do bloco.
  set +u
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"
  # `nvm install` sempre consulta o nodejs.org; `nvm use` primeiro evita rede quando o Node já está lá.
  nvm use "$NODE_MAJOR" >/dev/null 2>&1 || nvm install --no-progress "$NODE_MAJOR" >/dev/null
  nvm alias default "$NODE_MAJOR" >/dev/null
  # Shells interativos/de login novos: fixa o Node no fim do ~/.bashrc e ~/.profile, trocando a linha anterior.
  for rc in "$HOME/.bashrc" "$HOME/.profile"; do
    sed -i '/# cloud-setup: node$/d' "$rc" 2>/dev/null || true
    echo "export PATH=\"$(dirname "$(nvm which "$NODE_MAJOR")"):\$PATH\"  # cloud-setup: node" >> "$rc"
  done
  set -u
fi
NODE_BIN="$(dirname "$(command -v node)")"
log "Node $(node -v) em $NODE_BIN"
# O shell da sessão não lê o ~/.bashrc: o PATH do Node vai pelo arquivo de ambiente da sessão.
# Troca a linha anterior (retomada de sessão roda o hook de novo) em vez de acumular.
if [ -n "${CLAUDE_ENV_FILE:-}" ]; then
  sed -i '/# cloud-setup: node$/d' "$CLAUDE_ENV_FILE" 2>/dev/null || true
  echo "export PATH=\"$NODE_BIN:\$PATH\"  # cloud-setup: node" >> "$CLAUDE_ENV_FILE"
fi

# 2. pnpm 10 (o package.json não tem packageManager; o CI usa pnpm 10)
if [[ "$(pnpm -v 2>/dev/null)" != "$PNPM_MAJOR".* ]]; then
  corepack enable
  corepack prepare "pnpm@${PNPM_MAJOR}" --activate
fi
log "pnpm $(pnpm -v)"

# 3. Dependências (lockfile congelado, igual ao CI)
pnpm install --frozen-lockfile

# 4. Checagem rápida: se isto falhar, a VM não está pronta
pnpm exec tsc --noEmit
log "Pronto. Typecheck ok."
