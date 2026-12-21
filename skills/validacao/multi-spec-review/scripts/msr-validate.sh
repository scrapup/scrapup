#!/usr/bin/env bash
# msr-validate.sh — valida retornos JSON de agents contra o contrato canonico
# Validacao via jq puro (sem validador externo de JSON Schema); jq e o unico requisito.
# Contrato documental: schemas/agent-return.schema.json
set -u -o pipefail

SCHEMA=""
FILE=""

err() { echo "msr-validate: $*" >&2; }

usage() {
  cat <<'EOF'
Usage: msr-validate.sh --schema agent-return --file <retorno.json>
  --schema <nome>  schema a validar (suportado: agent-return)
  --file <path>    ficheiro JSON com o retorno do agent
Exit codes: 0 valido | 1 invalido (primeiro erro em stderr) | 2 preflight
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --schema) SCHEMA="${2:-}"; shift 2 ;;
      --file) FILE="${2:-}"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) err "flag desconhecida: $1"; usage; exit 2 ;;
    esac
  done
}

preflight() {
  command -v jq >/dev/null 2>&1 || { err "jq ausente no PATH. Instale com: brew install jq (macOS) ou apt-get install jq (Linux)."; exit 2; }

  [[ -n "$SCHEMA" ]] || { err "--schema obrigatorio."; usage; exit 2; }
  [[ "$SCHEMA" == "agent-return" ]] || { err "schema desconhecido: $SCHEMA (suportado: agent-return)."; exit 2; }
  [[ -n "$FILE" ]] || { err "--file obrigatorio."; usage; exit 2; }
  [[ -f "$FILE" && -r "$FILE" ]] || { err "ficheiro ilegivel ou inexistente: $FILE"; exit 2; }
}

# Programa jq que emite o PRIMEIRO erro encontrado, ou "OK" se o retorno e valido.
# first() avalia os geradores em ordem e interrompe no primeiro valor produzido,
# por isso os checks de presenca/tipo protegem os checks subsequentes.
JQ_CHECK='
first(
  (
    if type != "object" then "raiz do JSON deve ser object (encontrado \(type))" else empty end
  ),
  (
    [
      ["spec", "string"],
      ["dimensions_evaluated", "array"],
      ["findings", "array"],
      ["positives", "array"],
      ["decision", "string"],
      ["conditions", "array"],
      ["metrics", "object"],
      ["saga_writes", "array"]
    ][] as [$k, $t]
    | if (has($k) | not) then "campo obrigatorio ausente: \($k)"
      elif (.[$k] | type) != $t then "campo \($k) com tipo invalido (esperado \($t), encontrado \(.[$k] | type))"
      else empty end
  ),
  (
    .decision as $d
    | if (["GO", "GO_CONDITIONAL", "NO-GO"] | index($d)) == null
      then "campo decision fora do enum GO|GO_CONDITIONAL|NO-GO: \($d)"
      else empty end
  ),
  (
    .findings | to_entries[] | .key as $i | .value as $f
    | if ($f | type) != "object" then "findings[\($i)] com tipo invalido (esperado object)"
      else
        (
          [
            ["id", "string"],
            ["severity", "string"],
            ["cc_label", "string"],
            ["dimension", "string"],
            ["file", "string"],
            ["observation", "string"]
          ][] as [$k, $t]
          | if ($f | has($k) | not) then "findings[\($i)]: campo obrigatorio ausente: \($k)"
            elif ($f[$k] | type) != $t then "findings[\($i)]: campo \($k) com tipo invalido (esperado \($t), encontrado \($f[$k] | type))"
            else empty end
        ),
        (
          if (["Blocker", "Critical", "Major", "Minor", "Nit"] | index($f.severity)) == null
          then "findings[\($i)]: severity fora do enum Blocker|Critical|Major|Minor|Nit: \($f.severity)"
          else empty end
        ),
        (
          if ($f | has("line")) and (($f.line | type) != "number")
          then "findings[\($i)]: campo line com tipo invalido (esperado number, encontrado \($f.line | type))"
          else empty end
        )
      end
  ),
  (
    .metrics as $m
    | (
        [
          ["files_in_scope", "number"],
          ["files_evaluated", "number"],
          ["dimensions_evaluated_count", "number"],
          ["findings_count", "number"],
          ["findings_by_severity", "object"],
          ["positives_count", "number"],
          ["confidence_self_assessment", "string"]
        ][] as [$k, $t]
        | if ($m | has($k) | not) then "metrics: campo obrigatorio ausente: \($k)"
          elif ($m[$k] | type) != $t then "metrics: campo \($k) com tipo invalido (esperado \($t), encontrado \($m[$k] | type))"
          else empty end
      ),
      (
        if ($m | has("limitations_noted")) then
          if ($m.limitations_noted | type) != "array"
          then "metrics: campo limitations_noted com tipo invalido (esperado array, encontrado \($m.limitations_noted | type))"
          else
            ( $m.limitations_noted | to_entries[] | .key as $i | .value as $v
              | if ($v | type) == "string" then empty
                elif ($v | type) == "object"
                     and (($v | keys_unsorted | sort) == ["file", "reason"])
                     and (($v.file | type) == "string")
                     and (($v.reason | type) == "string")
                then empty
                else "metrics: limitations_noted[\($i)] deve ser string ou objeto {file, reason}"
                end )
          end
        else empty end
      ),
      (
        if ($m | has("turns")) and (($m.turns | type) != "number")
        then "metrics: campo turns com tipo invalido (esperado number, encontrado \($m.turns | type))"
        else empty end
      ),
      (
        if ($m | has("exceptional_reads")) and (($m.exceptional_reads | type) != "array")
        then "metrics: campo exceptional_reads com tipo invalido (esperado array, encontrado \($m.exceptional_reads | type))"
        else empty end
      )
  )
) // "OK"
'

main() {
  parse_args "$@"
  preflight

  if ! jq empty "$FILE" >/dev/null 2>&1; then
    err "JSON malformado: nao foi possivel fazer parse de $FILE"
    exit 1
  fi

  local result
  result="$(jq -r "$JQ_CHECK" "$FILE" 2>/dev/null)" \
    || { err "falha ao avaliar $FILE com jq."; exit 1; }

  if [[ "$result" != "OK" ]]; then
    err "$result"
    exit 1
  fi
  exit 0
}

main "$@"
