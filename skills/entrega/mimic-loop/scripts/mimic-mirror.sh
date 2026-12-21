#!/usr/bin/env bash
# mimic-mirror.sh — saga -> filesystem (human-readable), direccao unica
# Auto-imports from .mimic/mcp-notes-snapshot.json before mirroring if local-saga is sparse.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SAGA="$SCRIPT_DIR/mimic-saga.sh"
SYNC="$SCRIPT_DIR/mimic-sync.sh"

usage() {
  cat <<'EOF'
Usage:
  mimic-mirror.sh mirror-all <workspace> <project_name>
  mimic-mirror.sh mirror-guardrails <workspace> <project_name>
  mimic-mirror.sh mirror-progress <workspace> <project_name>

Auto-imports from .mimic/mcp-notes-snapshot.json if local-saga has fewer notes.
EOF
}

_auto_sync_if_needed() {
  local ws="$1" pname="$2"
  local snapshot="$ws/.mimic/mcp-notes-snapshot.json"
  [[ -f "$snapshot" ]] || return 0
  [[ -x "$SYNC" ]] || chmod +x "$SYNC" 2>/dev/null || return 0
  export MIMIC_WORKSPACE="$ws"
  "$SYNC" pull "$ws" --project-name "$pname" <"$snapshot" >/dev/null 2>&1 || true
}

_project_id() {
  export MIMIC_WORKSPACE="$1"
  "$SAGA" project-find --name "$2"
}

mirror_guardrails() {
  local ws="$1" pname="$2"
  export MIMIC_WORKSPACE="$ws"
  _auto_sync_if_needed "$ws" "$pname"
  local raw
  raw="$("$SAGA" note-list --project "$pname" --type technical --tag guardrail --json 2>/dev/null || echo '[]')"
  {
    echo "# Guardrails (mirror from saga)"
    echo "$raw" | jq -r '
      .[] | .c = (.content | if type == "string" then (try fromjson catch {}) else . end)
      | if (.c | type) == "object" and .c.sign != null
        then "### \(.c.sign)\n- **trigger:** \(.c.trigger)\n- **instruction:** \(.c.instruction)\n"
        else "### \(.title)\n\(.content)\n"
        end
    '
  } >"$ws/.mimic/guardrails.md"
}

mirror_progress() {
  local ws="$1" pname="$2"
  export MIMIC_WORKSPACE="$ws"
  _auto_sync_if_needed "$ws" "$pname"
  local raw
  raw="$("$SAGA" note-list --project "$pname" --json 2>/dev/null || echo '[]')"
  {
    echo "# Progress / notes mirror"
    echo "$raw" | jq -r '
      map(select(.tag != "guardrail"))
      | .[] | .c = (.content | if type == "string" then (try fromjson catch {}) else . end)
      | if (.c | type) == "object" and .c.iteration != null
        then "- [\(.type)/\(.tag // "-")] \(.title) — iter \(.c.iteration)"
        elif (.c | type) == "object" and .c.summary != null
        then "- [\(.type)/\(.tag // "-")] \(.title): \(.c.summary | .[0:120])"
        else "- [\(.type)/\(.tag // "-")] \(.title)"
        end
    '
  } >"$ws/.mimic/progress.md"
}

mirror_all() {
  mirror_guardrails "$@"
  mirror_progress "$@"
}

main() {
  [[ $# -ge 3 ]] || { usage; exit 1; }
  local ws
  ws="$(cd "$2" && pwd)"
  case "$1" in
    mirror-all) mirror_all "$ws" "$3" ;;
    mirror-guardrails) mirror_guardrails "$ws" "$3" ;;
    mirror-progress) mirror_progress "$ws" "$3" ;;
    *) usage; exit 1 ;;
  esac
}

main "$@"
