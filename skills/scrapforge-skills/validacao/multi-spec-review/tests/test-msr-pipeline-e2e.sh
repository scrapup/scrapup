#!/usr/bin/env bash
# test-msr-pipeline-e2e.sh — pipeline completo sem dispatch de agents
# scope → pack → budget → validate retornos fixture → dedup → ground truth do pack
set -u -o pipefail

source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

SCOPE_FILES="src/payment/payment.service.ts,src/payment/payment.module.ts,src/cache/cache.module.ts"

# --- 1. Pipeline deterministico -------------------------------------------------
REPO="$(setup_fixture_git)" || { echo "FAIL e2e-00 setup_fixture_git"; finish; }

SCOPE="$(mktemp "$MSR_TEST_TMPROOT/e2e-scope.XXXXXX")"
bash "$SCRIPTS_DIR/msr-scope.sh" --mode validate --repo "$REPO" --files "$SCOPE_FILES" --json > "$SCOPE"
assert_json e2e-01 "escopo tem 3 ficheiros elegiveis" "$SCOPE" '.files | length == 3'

OUT="$(mktemp -d "$MSR_TEST_TMPROOT/e2e-pack.XXXXXX")"
out="$(bash "$SCRIPTS_DIR/msr-pack.sh" --repo "$REPO" --scope "$SCOPE" --mode validate --out "$OUT" 2>/dev/null)"
rc=$?
assert_exit e2e-02 "msr-pack exit 0" 0 "$rc"

PACK_MD="$(echo "$out" | jq -r '.pack_md')"
PACK_JSON="$(echo "$out" | jq -r '.pack_json')"
assert_eq e2e-03 "pack_md existe" "0" "$([[ -f "$PACK_MD" ]] && echo 0 || echo 1)"
assert_eq e2e-04 "pack_json existe" "0" "$([[ -f "$PACK_JSON" ]] && echo 0 || echo 1)"

# --- 2. Orcamento ---------------------------------------------------------------
budget="$(bash "$SCRIPTS_DIR/msr-budget.sh" --manifest "$PACK_JSON" 2>/dev/null)"
rc=$?
assert_exit e2e-05 "msr-budget exit 0" 0 "$rc"
echo "$budget" > "$MSR_TEST_TMPROOT/e2e-budget.json"
assert_json e2e-06 "pack abaixo do teto default 120k" "$MSR_TEST_TMPROOT/e2e-budget.json" \
  '.over_budget == false'

# --- 3. Ground truth no pack (substituto de findings dos agents) ----------------
assert_contains e2e-07 "pack tem secao Mapa de DI" "$PACK_MD" "## Mapa de DI"
assert_contains e2e-08 "NOTIFICATION_GATEWAY NAO_ENCONTRADO no pack" "$PACK_MD" "NOTIFICATION_GATEWAY"
assert_contains e2e-09 "status NAO_ENCONTRADO visivel" "$PACK_MD" "NAO_ENCONTRADO"
assert_contains e2e-10 "token DINAMICO buildToken no pack" "$PACK_MD" "DINAMICO"
assert_contains e2e-11 "LoggerService NAO_ENCONTRADO no mapa DI" "$PACK_MD" "LoggerService"
assert_contains e2e-12 "secao Testes associados presente" "$PACK_MD" "## Testes associados"
assert_contains e2e-13 "secao Dependencias 1-hop presente" "$PACK_MD" "## Dependencias 1-hop"
assert_not_contains e2e-14 "conteudo .env nao vaza no pack" "$PACK_MD" "segredo123"

# --- 4. Pos-processamento: validate + dedup (retornos fixture = output agents) ---
RETURNS="$(mktemp -d "$MSR_TEST_TMPROOT/e2e-returns.XXXXXX")"
cp "$FIXTURES_DIR/returns/retorno-valido.json" "$RETURNS/reviewer-qa.json"
cp "$FIXTURES_DIR/returns/retorno-valido-2.json" "$RETURNS/reviewer-security.json"

for f in "$RETURNS"/*.json; do
  bash "$SCRIPTS_DIR/msr-validate.sh" --schema agent-return --file "$f" >/dev/null 2>&1
  assert_exit "e2e-val-$(basename "$f" .json)" "validate $(basename "$f") exit 0" 0 "$?"
done

# metrics single-shot
assert_json e2e-15 "qa fixture turns==1" "$RETURNS/reviewer-qa.json" '.metrics.turns == 1'
assert_json e2e-16 "security fixture turns==1" "$RETURNS/reviewer-security.json" '.metrics.turns == 1'

dedup_out="$(bash "$SCRIPTS_DIR/msr-dedup.sh" --findings "$RETURNS" 2>/dev/null)"
echo "$dedup_out" > "$MSR_TEST_TMPROOT/e2e-dedup.json"
assert_json e2e-17 "dedup detecta overlap qa+security em :49" "$MSR_TEST_TMPROOT/e2e-dedup.json" \
  '.groups | length >= 1'

# --- 5. Simulacao consolidacao (severidades B/C/M presentes nos fixtures) -------
assert_json e2e-18 "qa tem finding Major" "$RETURNS/reviewer-qa.json" \
  '[.findings[] | select(.severity == "Major")] | length >= 1'
assert_json e2e-19 "security tem finding Major" "$RETURNS/reviewer-security.json" \
  '[.findings[] | select(.severity == "Major")] | length >= 1'
assert_json e2e-20 "nenhum Blocker/Critical nos fixtures (GO_CONDITIONAL)" "$RETURNS/reviewer-qa.json" \
  '[.findings[] | select(.severity == "Blocker" or .severity == "Critical")] | length == 0'

# --- 6. SLA tokens (baseline vs novo) -------------------------------------------
EST="$(mktemp "$MSR_TEST_TMPROOT/e2e-est.XXXXXX.json")"
bash "$SCRIPTS_DIR/msr-baseline-estimate.sh" --manifest "$PACK_JSON" --files-count 3 --json > "$EST"
assert_json e2e-21 "SLA reducao >= 70% no escopo e2e" "$EST" '.meets_sla_70pct == true'

# --- 7. Telemetria (schema minimo sem saga) -------------------------------------
jq -n \
  --argjson pack "$(jq '.total_tokens_est' "$PACK_JSON")" \
  --argjson qa_turns "$(jq '.metrics.turns' "$RETURNS/reviewer-qa.json")" \
  '{
    consumption: { pack_tokens: $pack, agents: { "reviewer-qa": { turns: $qa_turns } } },
    limitations: []
  }' > "$MSR_TEST_TMPROOT/e2e-telemetry.json"
assert_json e2e-22 "telemetria tem pack_tokens" "$MSR_TEST_TMPROOT/e2e-telemetry.json" \
  '.consumption.pack_tokens > 0'

finish
