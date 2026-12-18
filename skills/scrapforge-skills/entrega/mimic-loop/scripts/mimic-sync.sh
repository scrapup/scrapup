#!/usr/bin/env bash
# mimic-sync.sh — bridge MCP→local-saga: reads a JSON dump of notes (from a Claude MCP tool call
# note_list) on stdin, and imports them into the local-saga store via mimic-saga.sh import-notes.
#
# The Claude controller session calls the MCP tool note_list, pipes the JSON output to this script,
# and local-saga becomes a faithful mirror of MCP for downstream scripts (metrics, mirror, guardrails).
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SAGA="$SCRIPT_DIR/mimic-saga.sh"

usage() {
  cat <<'EOF'
Usage:
  mimic-sync.sh pull <workspace> --project-name <name>
    Reads MCP note_list JSON array from stdin. Merges into local-saga (dedup by id).

  mimic-sync.sh clear <workspace> --project-name <name> [--keep-guardrails]
    Removes non-guardrail notes from local-saga for the project (pre-sync cleanup).

  mimic-sync.sh status <workspace>
    Shows local-saga note count vs what's loaded.

stdin: JSON array from MCP note_list (for pull subcommand).
EOF
}

cmd_pull() {
  local ws="" pname=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project-name) pname="${2:-}"; shift 2 ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  [[ -n "$pname" ]] || {
    [[ -f "$ws/.mimic/project.name" ]] && pname="$(cat "$ws/.mimic/project.name")"
  }
  [[ -n "$pname" ]] || { echo "mimic-sync: --project-name required or .mimic/project.name must exist" >&2; exit 1; }

  export MIMIC_WORKSPACE="$ws"
  local count
  count="$("$SAGA" import-notes --project-name "$pname")"
  echo "[SYNC] Imported/merged $count notes into local-saga for $pname"
}

cmd_clear() {
  local ws="" pname="" keep=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project-name) pname="${2:-}"; shift 2 ;;
      --keep-guardrails) keep="--keep-guardrails"; shift ;;
      *) ws="$1"; shift ;;
    esac
  done
  ws="$(cd "${ws:-.}" && pwd)"
  [[ -n "$pname" ]] || {
    [[ -f "$ws/.mimic/project.name" ]] && pname="$(cat "$ws/.mimic/project.name")"
  }
  [[ -n "$pname" ]] || { echo "mimic-sync: --project-name required" >&2; exit 1; }

  export MIMIC_WORKSPACE="$ws"
  local removed
  removed="$("$SAGA" clear-notes --project-name "$pname" $keep)"
  echo "[SYNC] Cleared $removed notes from local-saga for $pname"
}

cmd_status() {
  local ws="${1:-.}"
  ws="$(cd "$ws" && pwd)"
  export MIMIC_WORKSPACE="$ws"
  command -v jq >/dev/null 2>&1 || { echo "jq required" >&2; exit 1; }
  local sf="$ws/.mimic/local-saga/state.json"
  if [[ ! -f "$sf" ]]; then
    echo "[SYNC] local-saga: no state file"
    return 0
  fi
  local total projects
  total="$(jq '.notes | length' "$sf")"
  projects="$(jq '.projects | length' "$sf")"
  echo "[SYNC] local-saga: $projects project(s), $total note(s)"
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  case "$1" in
    pull) shift; cmd_pull "$@" ;;
    clear) shift; cmd_clear "$@" ;;
    status) shift; cmd_status "$@" ;;
    -h|--help) usage ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
