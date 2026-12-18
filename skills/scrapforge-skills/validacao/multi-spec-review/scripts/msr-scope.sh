#!/usr/bin/env bash
# msr-scope.sh — resolve o escopo de ficheiros para o multi-spec-review
# Saida (stdout): {"files": [...], "excluded": [{"file": "...", "reason": "..."}]}
set -u -o pipefail

MODE=""
REPO=""
BASE="main"
FILES_ARG=""

err() { echo "msr-scope: $*" >&2; }

usage() {
  cat <<'EOF'
Usage: msr-scope.sh --mode pr|validate --repo <path> [--base <ref>] [--files <a,b,c>] --json
  --mode pr        lista = git diff --name-only origin/{base}...HEAD (fallback {base}...HEAD)
  --mode validate  lista = --files (virgula-separado) ou git diff --name-only HEAD~1..HEAD
  --base <ref>     ref base para modo pr (default: main)
  --files <lista>  lista explicita de ficheiros (apenas modo validate)
  --json           saida JSON (sempre activa; flag aceite por contrato)
Exit codes: 0 ok | 1 erro de input/git | 2 dependencia ausente
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --mode) MODE="${2:-}"; shift 2 ;;
      --repo) REPO="${2:-}"; shift 2 ;;
      --base) BASE="${2:-}"; shift 2 ;;
      --files) FILES_ARG="${2:-}"; shift 2 ;;
      --json) shift ;;
      -h|--help) usage; exit 0 ;;
      *) err "flag desconhecida: $1"; usage; exit 1 ;;
    esac
  done
}

preflight() {
  command -v git >/dev/null 2>&1 || { err "git ausente no PATH. Instale com: brew install git (macOS) ou apt-get install git (Linux)."; exit 2; }
  command -v jq >/dev/null 2>&1 || { err "jq ausente no PATH. Instale com: brew install jq (macOS) ou apt-get install jq (Linux)."; exit 2; }

  case "$MODE" in
    pr|validate) ;;
    "") err "--mode obrigatorio (pr|validate)."; usage; exit 1 ;;
    *) err "--mode invalido: $MODE (esperado: pr|validate)."; exit 1 ;;
  esac

  [[ -n "$REPO" ]] || { err "--repo obrigatorio."; usage; exit 1; }
  [[ -d "$REPO" ]] || { err "--repo nao e um directorio: $REPO"; exit 1; }
  git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || { err "--repo nao e um repositorio git valido: $REPO"; exit 1; }
}

# Emite a lista bruta de ficheiros (um por linha) conforme o modo.
collect_files() {
  if [[ "$MODE" == "pr" ]]; then
    local range=""
    if git -C "$REPO" rev-parse --verify --quiet "origin/$BASE" >/dev/null 2>&1; then
      range="origin/$BASE...HEAD"
    elif git -C "$REPO" rev-parse --verify --quiet "$BASE" >/dev/null 2>&1; then
      range="$BASE...HEAD"
    else
      err "base ref nao encontrada: nem origin/$BASE nem $BASE existem no repo $REPO."
      exit 1
    fi
    git -C "$REPO" diff --name-only "$range" \
      || { err "git diff falhou para o range $range."; exit 1; }
  else
    if [[ -n "$FILES_ARG" ]]; then
      printf '%s\n' "$FILES_ARG" | tr ',' '\n'
    else
      git -C "$REPO" rev-parse --verify --quiet "HEAD~1" >/dev/null 2>&1 \
        || { err "HEAD~1 nao existe (repo sem commits suficientes); use --files para escopo explicito."; exit 1; }
      git -C "$REPO" diff --name-only HEAD~1..HEAD \
        || { err "git diff HEAD~1..HEAD falhou."; exit 1; }
    fi
  fi
}

# Classifica um ficheiro. Imprime a reason de exclusao ou vazio (incluido).
classify() {
  local path="$1"
  local base lower
  base="${path##*/}"
  lower="$(printf '%s' "$base" | tr '[:upper:]' '[:lower:]')"

  # gerados (componente de caminho)
  case "/$path" in
    */dist/*|*/build/*|*/coverage/*|*/node_modules/*) echo "generated"; return ;;
  esac

  # docs
  case "$lower" in
    *.md) echo "doc"; return ;;
  esac

  # lockfiles
  case "$base" in
    package-lock.json|yarn.lock|pnpm-lock.yaml) echo "lockfile"; return ;;
  esac

  # sensiveis (case-insensitive no basename)
  case "$lower" in
    .env*|*.pem|*key*|*credential*|*.secret*) echo "sensitive"; return ;;
  esac

  # configs json (excepto tsconfig.json e jest.config.*)
  case "$base" in
    tsconfig.json|jest.config.*) ;;
    *.json) echo "config"; return ;;
  esac

  # assets
  case "$lower" in
    *.png|*.jpg|*.jpeg|*.gif|*.svg|*.ico|*.woff|*.woff2|*.ttf|*.eot) echo "asset"; return ;;
  esac

  # removidos do working tree
  if [[ ! -e "$REPO/$path" ]]; then
    echo "deleted"
    return
  fi

  echo ""
}

main() {
  parse_args "$@"
  preflight

  local raw
  raw="$(collect_files)" || exit 1

  local files_nl=""
  local excluded_nl=""
  local f reason
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    # normaliza separadores e espacos nas pontas
    f="$(printf '%s' "$f" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
    [[ -n "$f" ]] || continue
    reason="$(classify "$f")"
    if [[ -z "$reason" ]]; then
      files_nl+="$f"$'\n'
    else
      excluded_nl+="$f"$'\t'"$reason"$'\n'
    fi
  done <<<"$raw"

  jq -n \
    --arg files "$files_nl" \
    --arg excluded "$excluded_nl" \
    '{
      files: ($files | split("\n") | map(select(length > 0))),
      excluded: ($excluded | split("\n") | map(select(length > 0))
                 | map(split("\t") | {file: .[0], reason: .[1]}))
    }'
}

main "$@"
