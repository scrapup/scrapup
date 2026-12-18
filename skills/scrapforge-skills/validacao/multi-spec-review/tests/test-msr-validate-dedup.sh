#!/usr/bin/env bash
# test-msr-validate-dedup.sh — casos do msr-validate.sh (6 fixtures de returns)
# e do msr-dedup.sh (grupo cross-spec, dir vazio, dir inexistente)
set -u -o pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

VALIDATE="$SCRIPTS_DIR/msr-validate.sh"
DEDUP="$SCRIPTS_DIR/msr-dedup.sh"

# copia das fixtures de returns (originais nunca tocadas)
RETURNS="$(mktemp -d "$MSR_TEST_TMPROOT/returns.XXXXXX")"
cp "$FIXTURES_DIR/returns/"*.json "$RETURNS/" \
  || { echo "FAIL val-setup falha ao copiar fixtures de returns"; finish; }

# --- msr-validate: 3 retornos validos (exit 0) ----------------------------------
bash "$VALIDATE" --schema agent-return --file "$RETURNS/retorno-valido.json" >/dev/null 2>&1
assert_exit val-01 "retorno-valido.json e valido (exit 0)" 0 "$?"

bash "$VALIDATE" --schema agent-return --file "$RETURNS/retorno-valido-2.json" >/dev/null 2>&1
assert_exit val-02 "retorno-valido-2.json e valido (exit 0)" 0 "$?"

bash "$VALIDATE" --schema agent-return --file "$RETURNS/retorno-formato-antigo.json" >/dev/null 2>&1
assert_exit val-03 "retorno-formato-antigo.json (formato antigo) e valido (exit 0)" 0 "$?"

# --- msr-validate: 3 retornos invalidos (exit 1) ----------------------------------
err="$(bash "$VALIDATE" --schema agent-return --file "$RETURNS/retorno-invalido-sem-metrics.json" 2>&1 >/dev/null)"
assert_exit val-04 "retorno sem metrics e invalido (exit 1)" 1 "$?"
assert_contains val-05 "erro de metrics ausente reportado em stderr" "$err" "metrics"

bash "$VALIDATE" --schema agent-return --file "$RETURNS/retorno-invalido-malformado.json" >/dev/null 2>&1
assert_exit val-06 "retorno com JSON malformado e invalido (exit 1)" 1 "$?"

err="$(bash "$VALIDATE" --schema agent-return --file "$RETURNS/retorno-invalido-severidade.json" 2>&1 >/dev/null)"
assert_exit val-07 "retorno com severidade fora do enum e invalido (exit 1)" 1 "$?"
assert_contains val-08 "erro de severity fora do enum reportado em stderr" "$err" "severity"

# --- msr-dedup: exatamente 1 grupo cross-spec --------------------------------------
out="$(bash "$DEDUP" --findings "$RETURNS" 2>/dev/null)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/dedup-out.json"
DD="$MSR_TEST_TMPROOT/dedup-out.json"

assert_exit ded-01 "dedup executa com exit 0" 0 "$rc"
assert_json ded-02 "exatamente 1 grupo detectado" "$DD" '.groups | length == 1'
assert_json ded-03 "grupo em payment.service.ts:49 com 2 findings" "$DD" \
  '.groups[0] | .file == "src/payment/payment.service.ts" and .line == 49 and (.findings | length == 2)'
assert_json ded-04 "grupo agrega 2 specs distintas (qa e security)" "$DD" \
  '.groups[0].findings | [.[].spec] | sort == ["reviewer-qa", "reviewer-security"]'

# --- msr-dedup: dir vazio -> groups:[] -----------------------------------------------
EMPTY="$(mktemp -d "$MSR_TEST_TMPROOT/empty.XXXXXX")"
out="$(bash "$DEDUP" --findings "$EMPTY" 2>/dev/null)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/dedup-empty.json"
assert_exit ded-05 "dir vazio executa com exit 0" 0 "$rc"
assert_json ded-06 "dir vazio produz groups:[]" "$MSR_TEST_TMPROOT/dedup-empty.json" \
  '.groups == []'

# --- msr-dedup: dir inexistente -> exit 2 ----------------------------------------------
bash "$DEDUP" --findings "$MSR_TEST_TMPROOT/nao-existe" >/dev/null 2>&1
assert_exit ded-07 "dir inexistente retorna exit 2" 2 "$?"

finish
