#!/usr/bin/env bash
# Testa scripts/cloud-setup.sh e o hook SessionStart num HOME e numa pasta descartáveis (Linux, sem Docker).
# Uso, na raiz do repo:  bash scripts/testa-cloud-setup.sh
# Copia os arquivos versionados (inclusive novos com `git add -N`) para /tmp/cloud-painelagentes.
# Não usa o nvm do usuário: no PATH fica só o Node da máquina (como o Node 22 da imagem cloud).
set -uo pipefail
BASE=/tmp/cloud-painelagentes
rm -rf "$BASE" && mkdir -p "$BASE/home" "$BASE/repo"
git ls-files -z | tar --null -T - -cf - | tar -xf - -C "$BASE/repo"
git -C "$BASE/repo" init -q

# Node prévio só se for < 24 (como o Node 22 da imagem): um Node 24 no PATH pularia a instalação pelo nvm.
P=/usr/local/bin:/usr/bin:/bin
OLD_NODE="$(command -v node 2>/dev/null || true)"
if [ -n "$OLD_NODE" ] && [ "$("$OLD_NODE" -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 99)" -lt 24 ]; then
  P="$(dirname "$OLD_NODE"):$P"
fi
run() { env -i HOME="$BASE/home" PATH="$P" LANG=C.UTF-8 "$@"; }
cd "$BASE/repo"

run bash scripts/cloud-setup.sh > "$BASE/run1.log" 2>&1; e1=$?
echo "run1 exit=$e1 | $(grep '^\[cloud-setup\]' "$BASE/run1.log" | tail -1)"
run bash scripts/cloud-setup.sh > "$BASE/run2.log" 2>&1; e2=$?
echo "run2 exit=$e2 | $(grep '^\[cloud-setup\]' "$BASE/run2.log" | tail -1)"
echo "linhas cloud-setup no .bashrc: $(cat "$BASE/home/.bashrc" 2>/dev/null | grep -c '# cloud-setup: node$')"
echo "linhas cloud-setup no .profile: $(cat "$BASE/home/.profile" 2>/dev/null | grep -c '# cloud-setup: node$')"

: > "$BASE/env"
hook() { run CLAUDE_PROJECT_DIR="$BASE/repo" CLOUD_SETUP_LOG="$BASE/cloud-setup.log" "$@" bash .claude/hooks/session-start.sh; }
hook CLAUDE_CODE_REMOTE=true CLAUDE_ENV_FILE="$BASE/env" > "$BASE/hook1.out"; h1=$?
echo "hook exit=$h1 | última linha: $(tail -1 "$BASE/hook1.out")"
echo "env file: $(cat "$BASE/env")"
echo "shell novo com env file: $(run bash -c ". $BASE/env; node -v")"

hook CLAUDE_CODE_REMOTE= > "$BASE/hook2.out"; h2=$?
echo "sem CLAUDE_CODE_REMOTE exit=$h2 | saída: $(wc -c < "$BASE/hook2.out") bytes"

# Falha forçada: setup que sai com erro; o hook tem de devolver exit 0 e o resumo FALHOU.
cp scripts/cloud-setup.sh "$BASE/cloud-setup.sh.bak"
printf '#!/usr/bin/env bash\necho "[cloud-setup] simulando erro" >&2\nexit 3\n' > scripts/cloud-setup.sh
hook CLAUDE_CODE_REMOTE=true CLAUDE_ENV_FILE="$BASE/env3" > "$BASE/hook3.out"; h3=$?
cp "$BASE/cloud-setup.sh.bak" scripts/cloud-setup.sh
echo "falha forçada exit=$h3 | $(head -1 "$BASE/hook3.out")"
