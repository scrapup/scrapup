#!/usr/bin/env bash
# mimic-init.sh — inicializa .mimic/ e projecto saga (via mimic-saga.sh)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SAGA="$SCRIPT_DIR/mimic-saga.sh"
SYNC="$SCRIPT_DIR/mimic-sync.sh"
FORCE=0
CLEAN_SAGA=0
WORKSPACE=""
PROJECT_NAME=""
TASK_FILE=""

log() { echo "[INIT] $*"; }

usage() {
  cat <<'EOF'
Usage: mimic-init.sh <workspace> [--project <name>] [--task-file <path>] [--force] [--clean-saga]
  --force        Remove .mimic/ and recreate from scratch
  --clean-saga   Also clear non-guardrail notes from local-saga on init
EOF
}

parse_args() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  WORKSPACE="$(cd "$1" && pwd)"; shift
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project) PROJECT_NAME="${2:-}"; shift 2 ;;
      --task-file|--tasks) TASK_FILE="${2:-}"; shift 2 ;;
      --force) FORCE=1; shift ;;
      --clean-saga) CLEAN_SAGA=1; shift ;;
      *) shift ;;
    esac
  done
  PROJECT_NAME="${PROJECT_NAME:-exec:mimic:default}"
}

ensure_mimic_dir() {
  local base="$WORKSPACE/.mimic"
  if [[ "$FORCE" -eq 1 && -d "$base" ]]; then
    rm -rf "$base"
  fi
  mkdir -p "$base"
  printf '%s\n' "$PROJECT_NAME" >"$base/project.name"
  echo "0" >"$base/.iteration"
  touch "$base/tasks.yaml"
  printf '%s\n' "# progress mirror (preenchido por mimic-mirror.sh)" >"$base/progress.md"
  printf '%s\n' "# guardrails mirror" >"$base/guardrails.md"
  touch "$base/errors.log"
  log "Criado .mimic/ ( .iteration, tasks.yaml, progress.md, guardrails.md, errors.log )"
}

create_project_and_guardrails() {
  export MIMIC_WORKSPACE="$WORKSPACE"
  if [[ ! -x "$SAGA" ]]; then chmod +x "$SAGA" 2>/dev/null || true; fi
  local pid
  pid="$("$SAGA" project-find --name "$PROJECT_NAME" || true)"
  if [[ -z "$pid" ]]; then
    pid="$("$SAGA" project-create --name "$PROJECT_NAME")"
    log "Projecto \"$PROJECT_NAME\" criado (id: $pid)"
  else
    log "Projecto \"$PROJECT_NAME\" ja existia (id: $pid)"
  fi

  local gr1 gr2 gr3
  gr1='{"sign":"Read Before Writing","trigger":"Antes de editar ficheiros","instruction":"Ler ficheiros alvo e convencoes do repo antes de escrever.","added_after":"init:0"}'
  gr2='{"sign":"Test After Changes","trigger":"Apos alterar codigo","instruction":"Executar testes impactados (TDAD) antes de considerar done.","added_after":"init:0"}'
  gr3='{"sign":"Commit Checkpoints","trigger":"Apos cada criterio de saida validado","instruction":"Commit com mensagem descritiva; commits sao memoria do processo.","added_after":"init:0"}'

  for gr in "$gr1" "$gr2" "$gr3"; do
    local sign
    sign="$(echo "$gr" | jq -r '.sign')"
    "$SAGA" note-save --title "guardrail-init: $sign" --content "$gr" --type technical --tag guardrail --project-id "$pid" >/dev/null
  done
  log "3 guardrails iniciais registados (notes tipo technical, tag guardrail)"
}

optional_tasks() {
  [[ -n "$TASK_FILE" ]] || return 0
  if [[ ! -f "$TASK_FILE" ]]; then
    log "AVISO: task file nao encontrado: $TASK_FILE"
    return 0
  fi
  if [[ -x "$SCRIPT_DIR/mimic-tasks.sh" ]]; then
    export MIMIC_WORKSPACE="$WORKSPACE"
    "$SCRIPT_DIR/mimic-tasks.sh" parse "$TASK_FILE" --json --cache 2>/dev/null | head -c 200 | jq . >/dev/null 2>&1 && log "Tasks parseadas via mimic-tasks.sh" || log "Parse de tasks: ver mimic-tasks.sh"
  else
    log "mimic-tasks.sh ausente — skip parse"
  fi
}

main() {
  parse_args "$@"
  if [[ -d "$WORKSPACE/.mimic" && "$FORCE" -ne 1 ]]; then
    log ".mimic/ ja existe — skip completo (use --force para reinicializar)"
    exit 0
  fi
  ensure_mimic_dir
  create_project_and_guardrails
  if [[ "$CLEAN_SAGA" -eq 1 ]]; then
    export MIMIC_WORKSPACE="$WORKSPACE"
    if [[ -x "$SAGA" ]]; then
      local removed
      removed="$("$SAGA" clear-notes --project-name "$PROJECT_NAME" --keep-guardrails 2>/dev/null || echo "0")"
      log "Limpeza local-saga: $removed notes removidas (guardrails preservados)"
    fi
    local snapshot="$WORKSPACE/.mimic/mcp-notes-snapshot.json"
    [[ -f "$snapshot" ]] && rm -f "$snapshot" && log "Snapshot MCP removido"
  fi
  optional_tasks
}

main "$@"
