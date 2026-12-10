#!/bin/bash
# SessionStart: prepara a VM das sessões cloud do Claude Code (Node 24, pnpm, deps, typecheck).
# Roda aqui, e não no setup script do ambiente, porque só a sessão tem o $CLAUDE_ENV_FILE (PATH do Node 24).
# Localmente (fora da nuvem) não faz nada. O filtro de 'authtoken' no resumo é defesa, caso um token entre no log.
set -uo pipefail
[ "${CLAUDE_CODE_REMOTE:-}" = "true" ] || exit 0

cd "${CLAUDE_PROJECT_DIR:-$(dirname "$0")/../..}"
LOG="${CLOUD_SETUP_LOG:-/tmp/cloud-setup.log}"  # outro caminho só nos testes locais
if bash scripts/cloud-setup.sh >> "$LOG" 2>&1; then
  grep '^\[cloud-setup\]' "$LOG" | tail -1
else
  # Não bloqueia a sessão: o resumo entra no contexto para a sessão relatar e corrigir.
  echo "[cloud-setup] FALHOU (exit $?). Últimas linhas de $LOG:"
  grep -v -i 'authtoken' "$LOG" | tail -15
fi
exit 0
