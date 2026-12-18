#!/usr/bin/env bash
# msr-dedup.sh — detecta candidatos a sobreposicao cross-spec nos retornos de agents
# Agrupa findings por file:line e emite APENAS grupos com 2+ findings de specs DIFERENTES.
# Findings sem line nunca agrupam (o dedup semantico do orquestrador cuida deles).
# Saida (stdout): {"groups": [{"file": "...", "line": N, "findings": [{"spec","id","severity","cc_label"}]}]}
set -u -o pipefail

FINDINGS_DIR=""
TMP=""

err() { echo "msr-dedup: $*" >&2; }

usage() {
  cat <<'EOF'
Usage: msr-dedup.sh --findings <dir>
  --findings <dir>  directorio com os retornos *.json dos agents
Comportamento:
  - JSON invalido no dir: ignorado com warning em stderr (nao aborta)
  - dir vazio ou sem grupos: exit 0 com {"groups": []}
Exit codes: 0 ok | 2 preflight
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --findings) FINDINGS_DIR="${2:-}"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) err "flag desconhecida: $1"; usage; exit 2 ;;
    esac
  done
}

preflight() {
  command -v jq >/dev/null 2>&1 || { err "jq ausente no PATH. Instale com: brew install jq (macOS) ou apt-get install jq (Linux)."; exit 2; }

  [[ -n "$FINDINGS_DIR" ]] || { err "--findings obrigatorio."; usage; exit 2; }
  [[ -d "$FINDINGS_DIR" ]] || { err "--findings nao e um directorio: $FINDINGS_DIR"; exit 2; }
}

# Extrai de um retorno valido os findings com file e line, anotados com a spec.
# Retornos sem spec string ou sem findings array sao ignorados silenciosamente
# (a validacao estrutural e responsabilidade de msr-validate.sh).
extract_findings() {
  local file="$1"
  jq -c '
    if (type == "object")
       and ((.spec? | type) == "string")
       and ((.findings? | type) == "array")
    then
      .spec as $spec
      | .findings[]
      | select(type == "object")
      | select(((.file? | type) == "string") and ((.line? | type) == "number"))
      | {
          file: .file,
          line: .line,
          spec: $spec,
          id: (if (.id? | type) == "string" then .id else "" end),
          severity: (if (.severity? | type) == "string" then .severity else "" end),
          cc_label: (if (.cc_label? | type) == "string" then .cc_label else "" end)
        }
    else empty end
  ' "$file"
}

main() {
  parse_args "$@"
  preflight

  TMP="$(mktemp)" || { err "falha ao criar ficheiro temporario."; exit 2; }
  trap '[[ -n "$TMP" ]] && rm -f "$TMP"' EXIT

  local f
  for f in "$FINDINGS_DIR"/*.json; do
    [[ -e "$f" ]] || continue
    if ! jq empty "$f" >/dev/null 2>&1; then
      err "aviso: JSON invalido ignorado: $f"
      continue
    fi
    extract_findings "$f" >>"$TMP"
  done

  jq -s '
    group_by([.file, .line])
    | map(select((map(.spec) | unique | length) >= 2))
    | map({
        file: .[0].file,
        line: .[0].line,
        findings: map({spec, id, severity, cc_label})
      })
    | {groups: .}
  ' "$TMP"
}

main "$@"
