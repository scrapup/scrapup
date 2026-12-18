#!/usr/bin/env bash
# mimic-saga.sh — wrapper de acesso ao saga MCP com fallback para .mimic/local-saga/
# Dependencias: bash, jq. macOS/Linux.
set -euo pipefail

MIMIC_WORKSPACE="${MIMIC_WORKSPACE:-$(pwd)}"
STATE_DIR="$MIMIC_WORKSPACE/.mimic/local-saga"
STATE_FILE="$STATE_DIR/state.json"
USE_MCP="${MIMIC_USE_MCP:-0}"

_die() { echo "mimic-saga: $*" >&2; exit 1; }

_need_jq() {
  command -v jq >/dev/null 2>&1 || _die "jq is required"
}

_init_state() {
  mkdir -p "$STATE_DIR"
  if [[ ! -f "$STATE_FILE" ]]; then
    printf '%s\n' '{"projects":[],"tasks":[],"notes":[],"comments":[]}' >"$STATE_FILE"
  fi
}

_read_state() { _need_jq; _init_state; jq -c '.' "$STATE_FILE"; }

_write_state() {
  local json="$1"
  _need_jq
  mkdir -p "$STATE_DIR"
  printf '%s\n' "$json" >"$STATE_FILE"
}

_fallback_msg() {
  if [[ "$USE_MCP" != "1" ]]; then
    echo "[FALLBACK] local-saga store ($STATE_FILE)" >&2
  fi
}

_next_id() {
  local kind="$1"
  _need_jq
  local st
  st="$(_read_state)"
  echo "$st" | jq -r --arg k "$kind" '
    if $k == "project" then ([.projects[].id | tonumber] | max // 0) + 1
    elif $k == "task" then ([.tasks[].id | tonumber] | max // 0) + 1
    elif $k == "note" then ([.notes[].id | tonumber] | max // 0) + 1
    elif $k == "comment" then ([.comments[].id | tonumber] | max // 0) + 1
    else 1 end | tostring
  '
}

cmd_health() {
  if command -v jq >/dev/null 2>&1; then
    echo "OK"
  else
    echo "UNAVAILABLE"
  fi
  exit 0
}

cmd_project_find() {
  local name=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --name) name="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$name" ]] || _die "project-find requires --name"
  _fallback_msg
  local st pid
  st="$(_read_state)"
  pid="$(echo "$st" | jq -r --arg n "$name" '.projects[] | select(.name == $n) | .id' | head -1)"
  echo "${pid:-}"
}

cmd_project_create() {
  local name=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --name) name="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$name" ]] || _die "project-create requires --name"
  _fallback_msg
  local st existing id
  st="$(_read_state)"
  existing="$(echo "$st" | jq -r --arg n "$name" '.projects[] | select(.name == $n) | .id' | head -1)"
  if [[ -n "$existing" ]]; then
    echo "$existing"
    return 0
  fi
  id="$(_next_id project)"
  st="$(echo "$st" | jq --arg id "$id" --arg name "$name" '.projects += [{id: $id, name: $name}]')"
  _write_state "$st"
  echo "$id"
}

cmd_note_list() {
  local project="" ntype="" tag="" json_out=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project) project="${2:-}"; shift 2 ;;
      --type) ntype="${2:-}"; shift 2 ;;
      --tag) tag="${2:-}"; shift 2 ;;
      --json) json_out=1; shift ;;
      *) shift ;;
    esac
  done
  _fallback_msg
  local st pid
  st="$(_read_state)"
  pid="$(echo "$st" | jq -r --arg n "$project" '.projects[] | select(.name == $n) | .id' | head -1)"
  [[ -n "$pid" ]] || { [[ "$json_out" == 1 ]] && echo '[]' || echo ""; return 0; }
  local filtered
  filtered="$(echo "$st" | jq --arg pid "$pid" --arg ty "$ntype" --arg tg "$tag" '
    .notes | map(select(.project_id == $pid))
    | if $ty != "" then map(select(.type == $ty)) else . end
    | if $tg != "" then map(select(.tag == $tg)) else . end
  ')"
  if [[ "$json_out" == 1 ]]; then
    echo "$filtered"
  else
    echo "$filtered" | jq -r '.[] | "[\(.type)] \(.title)"'
  fi
}

cmd_note_save() {
  local title="" content="{}" ntype="technical" tag="" project_id=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --title) title="${2:-}"; shift 2 ;;
      --content) content="${2:-}"; shift 2 ;;
      --type) ntype="${2:-}"; shift 2 ;;
      --tag) tag="${2:-}"; shift 2 ;;
      --project-id) project_id="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$title" && -n "$project_id" ]] || _die "note-save requires --title and --project-id"
  _fallback_msg
  local st id
  st="$(_read_state)"
  id="$(_next_id note)"
  if echo "$content" | jq . >/dev/null 2>&1; then
    st="$(echo "$st" | jq --arg id "$id" --arg pid "$project_id" --arg title "$title" --argjson content "$content" \
      --arg type "$ntype" --arg tag "$tag" \
      '.notes += [{id: $id, project_id: $pid, title: $title, content: $content, type: $type, tag: $tag}]')"
  else
    st="$(echo "$st" | jq --arg id "$id" --arg pid "$project_id" --arg title "$title" --arg content "$content" \
      --arg type "$ntype" --arg tag "$tag" \
      '.notes += [{id: $id, project_id: $pid, title: $title, content: $content, type: $type, tag: $tag}]')"
  fi
  _write_state "$st"
  echo "$id"
}

cmd_task_list() {
  local project_id="" status="" json_out=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project-id) project_id="${2:-}"; shift 2 ;;
      --status) status="${2:-}"; shift 2 ;;
      --json) json_out=1; shift ;;
      *) shift ;;
    esac
  done
  [[ -n "$project_id" ]] || _die "task-list requires --project-id"
  _fallback_msg
  local st filtered
  st="$(_read_state)"
  filtered="$(echo "$st" | jq --arg pid "$project_id" --arg st "$status" '
    .tasks | map(select(.project_id == $pid and (.parent_id == null or .parent_id == "")))
    | if $st != "" then map(select(.status == $st)) else . end
  ')"
  if [[ "$json_out" == 1 ]]; then
    echo "$filtered"
  else
    echo "$filtered" | jq -r '.[] | "\(.id) [\(.status)] \(.title)"'
  fi
}

cmd_task_create() {
  local project_id="" title="" description=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project-id) project_id="${2:-}"; shift 2 ;;
      --title) title="${2:-}"; shift 2 ;;
      --description) description="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$project_id" && -n "$title" ]] || _die "task-create requires --project-id and --title"
  _fallback_msg
  local st id
  st="$(_read_state)"
  id="$(_next_id task)"
  st="$(echo "$st" | jq --arg id "$id" --arg pid "$project_id" --arg title "$title" --arg desc "$description" \
    '.tasks += [{id: $id, project_id: $pid, title: $title, description: $desc, status: "todo", parent_id: ""}]')"
  _write_state "$st"
  echo "$id"
}

cmd_task_update() {
  local id="" status=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --id) id="${2:-}"; shift 2 ;;
      --status) status="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$id" && -n "$status" ]] || _die "task-update requires --id and --status"
  _fallback_msg
  local st
  st="$(_read_state)"
  st="$(echo "$st" | jq --arg id "$id" --arg st "$status" '
    .tasks |= map(if .id == $id then .status = $st else . end)
  ')"
  _write_state "$st"
  echo "ok"
}

cmd_subtask_create() {
  local task_id="" title=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --task-id) task_id="${2:-}"; shift 2 ;;
      --title) title="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$task_id" && -n "$title" ]] || _die "subtask-create requires --task-id and --title"
  _fallback_msg
  local st parent project_id id
  st="$(_read_state)"
  parent="$(echo "$st" | jq -c --arg id "$task_id" '.tasks[] | select(.id == $id)' | head -1)"
  [[ -n "$parent" ]] || _die "parent task not found"
  project_id="$(echo "$parent" | jq -r '.project_id')"
  id="$(_next_id task)"
  st="$(echo "$st" | jq --arg id "$id" --arg pid "$project_id" --arg title "$title" --arg parent "$task_id" \
    '.tasks += [{id: $id, project_id: $pid, title: $title, description: "", status: "todo", parent_id: $parent}]')"
  _write_state "$st"
  echo "$id"
}

cmd_comment_add() {
  local task_id="" content=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --task-id) task_id="${2:-}"; shift 2 ;;
      --content) content="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done
  [[ -n "$task_id" && -n "$content" ]] || _die "comment-add requires --task-id and --content"
  _fallback_msg
  local st id
  st="$(_read_state)"
  id="$(_next_id comment)"
  st="$(echo "$st" | jq --arg id "$id" --arg tid "$task_id" --arg content "$content" \
    '.comments += [{id: $id, task_id: $tid, content: $content}]')"
  _write_state "$st"
  echo "$id"
}

cmd_comment_list() {
  local task_id="" json_out=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --task-id) task_id="${2:-}"; shift 2 ;;
      --json) json_out=1; shift ;;
      *) shift ;;
    esac
  done
  [[ -n "$task_id" ]] || _die "comment-list requires --task-id"
  _fallback_msg
  local st filtered
  st="$(_read_state)"
  filtered="$(echo "$st" | jq --arg tid "$task_id" '.comments | map(select(.task_id == $tid))')"
  if [[ "$json_out" == 1 ]]; then
    echo "$filtered"
  else
    echo "$filtered" | jq -r '.[] | "[\(.id)] \(.content)"'
  fi
}

cmd_import_notes() {
  local project_name="" project_id=""
  _need_jq
  local notes_json
  notes_json="$(cat)"
  echo "$notes_json" | jq -e 'type == "array"' >/dev/null 2>&1 || _die "import-notes: stdin must be a JSON array"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project-name) project_name="${2:-}"; shift 2 ;;
      --project-id) project_id="${2:-}"; shift 2 ;;
      *) shift ;;
    esac
  done

  local st
  st="$(_read_state)"

  if [[ -n "$project_name" && -z "$project_id" ]]; then
    project_id="$(echo "$st" | jq -r --arg n "$project_name" '.projects[] | select(.name == $n) | .id' | head -1)"
    if [[ -z "$project_id" ]]; then
      project_id="$(_next_id project)"
      st="$(echo "$st" | jq --arg id "$project_id" --arg name "$project_name" '.projects += [{id: $id, name: $name}]')"
    fi
  fi
  [[ -n "$project_id" ]] || _die "import-notes: --project-name or --project-id required"

  local merged
  merged="$(echo "$notes_json" | jq -c --arg pid "$project_id" '
    [.[] | {
      id: (.id | tostring),
      project_id: $pid,
      title: .title,
      content: (if (.content | type) == "string" then ((.content | fromjson?) // .content) else .content end),
      type: .note_type,
      tag: (if (.tags | type) == "string" then (.tags | fromjson? // []) else (.tags // []) end | .[0] // "")
    }]
  ')"

  st="$(echo "$st" | jq --argjson incoming "$merged" --arg pid "$project_id" '
    .notes as $existing
    | ($existing | map(.id) | map(tostring)) as $existing_ids
    | ($existing | [.[] | select(.tag == "guardrail" and (.content | type) == "object" and .content.sign != null) | .content.sign]) as $existing_signs
    | ($incoming | map(select(
        ((.id | tostring) as $id | $existing_ids | index($id) | not)
        and (if .tag == "guardrail" and (.content | type) == "object" and .content.sign != null
             then (.content.sign as $s | $existing_signs | index($s) | not)
             else true end)
      ))) as $new
    | .notes = ($existing + $new)
  ')"

  _write_state "$st"
  local count
  count="$(echo "$merged" | jq 'length')"
  echo "$count"
}

cmd_clear_notes() {
  local project_name="" keep_guardrails=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --project-name) project_name="${2:-}"; shift 2 ;;
      --keep-guardrails) keep_guardrails=1; shift ;;
      *) shift ;;
    esac
  done
  [[ -n "$project_name" ]] || _die "clear-notes: --project-name required"
  _need_jq
  local st pid
  st="$(_read_state)"
  pid="$(echo "$st" | jq -r --arg n "$project_name" '.projects[] | select(.name == $n) | .id' | head -1)"
  [[ -n "$pid" ]] || { echo "0"; return 0; }

  local before after removed
  before="$(echo "$st" | jq --arg pid "$pid" '[.notes[] | select(.project_id == $pid)] | length')"
  if [[ "$keep_guardrails" -eq 1 ]]; then
    st="$(echo "$st" | jq --arg pid "$pid" '.notes |= map(select(.project_id != $pid or .tag == "guardrail"))')"
  else
    st="$(echo "$st" | jq --arg pid "$pid" '.notes |= map(select(.project_id != $pid))')"
  fi
  after="$(echo "$st" | jq --arg pid "$pid" '[.notes[] | select(.project_id == $pid)] | length')"
  removed=$((before - after))

  _write_state "$st"
  echo "$removed"
}

usage() {
  cat <<'EOF'
Usage: mimic-saga.sh <subcommand> [options]
  note-list   --project <name> [--type <t>] [--tag <t>] [--json]
  note-save   --title <t> --content <json> --type <t> [--tag <t>] --project-id <id>
  task-list   --project-id <id> [--status todo|done] [--json]
  task-create --project-id <id> --title <t> [--description <d>]
  task-update --id <id> --status <todo|done|in_progress>
  subtask-create --task-id <id> --title <t>
  comment-add --task-id <id> --content <text>
  comment-list --task-id <id> [--json]
  import-notes --project-name <n> [--project-id <id>]   # JSON array on stdin
  clear-notes  --project-name <n> [--keep-guardrails]
  project-create --name <n>
  project-find   --name <n>
  health | health-check
Env: MIMIC_WORKSPACE (default pwd), MIMIC_USE_MCP=1 to skip [FALLBACK] stderr.
EOF
}

main() {
  [[ $# -ge 1 ]] || { usage; exit 1; }
  local sub="$1"
  shift
  case "$sub" in
    health|health-check) cmd_health ;;
    project-find) cmd_project_find "$@" ;;
    project-create) cmd_project_create "$@" ;;
    note-list) cmd_note_list "$@" ;;
    note-save) cmd_note_save "$@" ;;
    task-list) cmd_task_list "$@" ;;
    task-create) cmd_task_create "$@" ;;
    task-update) cmd_task_update "$@" ;;
    subtask-create) cmd_subtask_create "$@" ;;
    comment-add) cmd_comment_add "$@" ;;
    comment-list) cmd_comment_list "$@" ;;
    import-notes) cmd_import_notes "$@" ;;
    clear-notes) cmd_clear_notes "$@" ;;
    -h|--help|help) usage; exit 0 ;;
    *) _die "unknown subcommand: $sub" ;;
  esac
}

main "$@"
