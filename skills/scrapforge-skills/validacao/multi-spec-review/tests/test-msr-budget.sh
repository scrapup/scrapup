#!/usr/bin/env bash
# test-msr-budget.sh — casos do msr-budget.sh (over_budget, options) e das
# acoes --degrade do msr-pack.sh (diff-first, drop-tests, drop-files,
# split-batches, acao desconhecida, determinismo sem degrade)
set -u -o pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

PACK="$SCRIPTS_DIR/msr-pack.sh"
BUDGET="$SCRIPTS_DIR/msr-budget.sh"

# --- setup: repo com 2 commits (modo validate com base HEAD~1) -------------------
REPO="$(setup_fixture_git)" || { echo "FAIL bud-setup falha ao preparar fixture git"; finish; }
printf '\n// MARK_BIG alteracao\n' >> "$REPO/src/payment/big-file.service.ts"
printf '\n// MARK_PAY alteracao\n' >> "$REPO/src/payment/payment.service.ts"
printf 'export const NOVO = 1;\n' > "$REPO/src/payment/novo.ts"
git_commit_all "$REPO" "segundo commit" || { echo "FAIL bud-setup falha ao commitar"; finish; }

jq -n '{files: ["src/payment/big-file.service.ts",
                "src/payment/payment.service.ts",
                "src/payment/novo.ts"],
        excluded: []}' > "$MSR_TEST_TMPROOT/bud-scope.json"

pack_run() { # out_dir [args extra...]
  local out_dir="$1"; shift
  bash "$PACK" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/bud-scope.json" \
    --mode validate --out "$out_dir" "$@"
}

res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-base" 2>&1)"
rc=$?
assert_exit bud-01 "pack base (sem degrade) executa com exit 0" 0 "$rc"
BASE_MD="$(printf '%s' "$res" | jq -r '.pack_md' 2>/dev/null)"
BASE_JSON="$(printf '%s' "$res" | jq -r '.pack_json' 2>/dev/null)"
[[ -f "$BASE_JSON" ]] || { _fail bud-02 "manifest base existe" "saida: $res"; finish; }
BASE_TOTAL="$(jq -r '.total_tokens_est' "$BASE_JSON")"
BASE_TESTS="$(jq -r '.sections.tests.tokens_est' "$BASE_JSON")"

# --- msr-budget: over_budget por limite ------------------------------------------
out="$(bash "$BUDGET" --manifest "$BASE_JSON" 2>&1)"; rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/bud-default.json"
assert_exit bud-02 "budget com limite default executa com exit 0" 0 "$rc"
assert_json bud-03 "abaixo do limite default: over_budget false" \
  "$MSR_TEST_TMPROOT/bud-default.json" \
  ".over_budget == false and .limit == 120000 and .total == $BASE_TOTAL"

out="$(bash "$BUDGET" --manifest "$BASE_JSON" --limit 100 2>&1)"
echo "$out" > "$MSR_TEST_TMPROOT/bud-small.json"
assert_json bud-04 "acima do limite 100: over_budget true" \
  "$MSR_TEST_TMPROOT/bud-small.json" '.over_budget == true and .limit == 100'

# --- options applicable coerentes --------------------------------------------------
assert_json bud-05 "options traz as 4 acoes" "$MSR_TEST_TMPROOT/bud-default.json" \
  '[.options[].action] == ["diff-first", "drop-tests", "split-batches", "drop-files"]'
assert_json bud-06 "diff-first applicable em modo validate" \
  "$MSR_TEST_TMPROOT/bud-default.json" \
  '[.options[] | select(.action == "diff-first")] | .[0].applicable == true'
assert_json bud-07 "drop-tests applicable coerente com tokens da secao tests" \
  "$MSR_TEST_TMPROOT/bud-default.json" \
  "[.options[] | select(.action == \"drop-tests\")] | .[0].applicable == ($BASE_TESTS > 0) and .[0].estimated_reduction == $BASE_TESTS"
assert_json bud-08 "split-batches applicable so quando over_budget" \
  "$MSR_TEST_TMPROOT/bud-default.json" \
  '[.options[] | select(.action == "split-batches")] | .[0].applicable == false'
assert_json bud-09 "split-batches applicable true com limite 100" \
  "$MSR_TEST_TMPROOT/bud-small.json" \
  '[.options[] | select(.action == "split-batches")] | .[0].applicable == true'
assert_json bud-10 "drop-files sempre applicable, com top 5 no detail" \
  "$MSR_TEST_TMPROOT/bud-default.json" \
  '[.options[] | select(.action == "drop-files")] | .[0].applicable == true and (.[0].detail | contains("big-file.service.ts"))'
assert_json bud-11 "sections com 6 entradas e pct calculado" \
  "$MSR_TEST_TMPROOT/bud-default.json" \
  '(.sections | length == 6) and ([.sections[].pct] | add | . > 99 and . < 101)'

# --- degrade diff-first -------------------------------------------------------------
res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-df" --degrade diff-first 2>&1)"
rc=$?
DF_JSON="$(printf '%s' "$res" | jq -r '.pack_json' 2>/dev/null)"
assert_exit bud-12 "degrade diff-first executa com exit 0" 0 "$rc"
assert_json bud-13 "diff-first reduz o total de tokens" "$DF_JSON" \
  ".total_tokens_est < $BASE_TOTAL and .degrade == \"diff-first\""
assert_json bud-14 "diff-first torna arquivos com base git diff_only" "$DF_JSON" \
  '[.files[] | select(.path == "src/payment/big-file.service.ts" or .path == "src/payment/payment.service.ts")
   | .diff_only] | (length == 2) and all'
assert_json bud-15 "diff-first mantem arquivo novo integral" "$DF_JSON" \
  '[.files[] | select(.path == "src/payment/novo.ts")] | .[0].diff_only == false'

# --- degrade drop-tests ---------------------------------------------------------------
res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-dt" --degrade drop-tests 2>&1)"
rc=$?
DT_MD="$(printf '%s' "$res" | jq -r '.pack_md' 2>/dev/null)"
DT_JSON="$(printf '%s' "$res" | jq -r '.pack_json' 2>/dev/null)"
assert_exit bud-16 "degrade drop-tests executa com exit 0" 0 "$rc"
assert_contains bud-17 "drop-tests substitui a secao por aviso" "$DT_MD" \
  "_Testes associados removidos por decisao de orcamento._"
assert_not_contains bud-18 "drop-tests nao renderiza nenhum teste" "$DT_MD" \
  "### src/payment/payment.service.spec.ts"
assert_json bud-19 "drop-tests zera o conteudo de tests no manifest" "$DT_JSON" \
  ".sections.tests.tokens_est < $BASE_TESTS and .degrade == \"drop-tests\""

# --- degrade drop-files -----------------------------------------------------------------
res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-dr" --degrade drop-files \
        --drop "src/payment/big-file.service.ts" 2>&1)"
rc=$?
DR_MD="$(printf '%s' "$res" | jq -r '.pack_md' 2>/dev/null)"
DR_JSON="$(printf '%s' "$res" | jq -r '.pack_json' 2>/dev/null)"
assert_exit bud-20 "degrade drop-files executa com exit 0" 0 "$rc"
assert_json bud-21 "drop-files marca dropped:true no manifest" "$DR_JSON" \
  '[.files[] | select(.path == "src/payment/big-file.service.ts")] | .[0].dropped == true'
assert_not_contains bud-22 "arquivo dropado fora da secao Arquivos" "$DR_MD" \
  "### src/payment/big-file.service.ts"
assert_not_contains bud-23 "arquivo dropado fora do Diff (marker ausente)" "$DR_MD" \
  "MARK_BIG"
assert_not_contains bud-24 "corpo do arquivo dropado fora de todas as secoes" "$DR_MD" \
  "computeMetric01"
assert_contains bud-25 "arquivos nao dropados continuam no pack" "$DR_MD" \
  "### src/payment/payment.service.ts"

# --- degrade split-batches ---------------------------------------------------------------
res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-sb" --degrade split-batches --batch-size 2000 2>&1)"
rc=$?
echo "$res" > "$MSR_TEST_TMPROOT/bud-sb.json"
assert_exit bud-26 "degrade split-batches executa com exit 0" 0 "$rc"
K="$(jq -r '.packs | length' "$MSR_TEST_TMPROOT/bud-sb.json" 2>/dev/null)"
if [[ "$K" =~ ^[0-9]+$ && "$K" -ge 2 ]]; then
  _ok bud-27 "split-batches gera K >= 2 lotes (K=$K)"
else
  _fail bud-27 "split-batches gera K >= 2 lotes" "K obtido: $K"
fi
sb_ok=1
sb_det=""
i=1
for j in $(jq -r '.packs[].pack_json' "$MSR_TEST_TMPROOT/bud-sb.json" 2>/dev/null); do
  if ! jq -e --argjson i "$i" --argjson k "$K" \
      '.batch.index == $i and .batch.total == $k' "$j" >/dev/null 2>&1; then
    sb_ok=0; sb_det+="batch.index/total invalido em $j; "
  fi
  if ! jq -e '.total_tokens_est <= 2000 or ((.oversize // false) and (.files | length == 1))' \
      "$j" >/dev/null 2>&1; then
    sb_ok=0; sb_det+="lote excede o limite sem ser oversize unitario: $j; "
  fi
  i=$((i + 1))
done
if [[ $sb_ok -eq 1 ]]; then
  _ok bud-28 "cada lote tem batch.index/total e respeita limite ou oversize unitario"
else
  _fail bud-28 "cada lote tem batch.index/total e respeita limite ou oversize unitario" "$sb_det"
fi

# limite minusculo: lotes unitarios oversize
res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-sb2" --degrade split-batches --batch-size 50 2>&1)"
echo "$res" > "$MSR_TEST_TMPROOT/bud-sb2.json"
sb2_ok=1
for j in $(jq -r '.packs[].pack_json' "$MSR_TEST_TMPROOT/bud-sb2.json" 2>/dev/null); do
  jq -e '(.oversize == true) and (.files | length == 1)' "$j" >/dev/null 2>&1 || sb2_ok=0
done
if [[ "$(jq -r '.packs | length' "$MSR_TEST_TMPROOT/bud-sb2.json" 2>/dev/null)" == "3" && $sb2_ok -eq 1 ]]; then
  _ok bud-29 "batch-size minusculo gera lotes unitarios oversize:true"
else
  _fail bud-29 "batch-size minusculo gera lotes unitarios oversize:true" \
    "saida: $(cat "$MSR_TEST_TMPROOT/bud-sb2.json")"
fi

# --- acao desconhecida -> exit 1 ------------------------------------------------------------
pack_run "$MSR_TEST_TMPROOT/bud-out-x" --degrade compress >/dev/null 2>&1
assert_exit bud-30 "acao de degradacao desconhecida retorna exit 1" 1 "$?"

# --- degrade nunca aplicado sem flag (determinismo byte a byte) -----------------------------
res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-n1" 2>&1)"
N1_MD="$(printf '%s' "$res" | jq -r '.pack_md')"
N1_JSON="$(printf '%s' "$res" | jq -r '.pack_json')"
res="$(pack_run "$MSR_TEST_TMPROOT/bud-out-n2" 2>&1)"
N2_MD="$(printf '%s' "$res" | jq -r '.pack_md')"
N2_JSON="$(printf '%s' "$res" | jq -r '.pack_json')"
if cmp -s "$N1_MD" "$N2_MD" && cmp -s "$N1_JSON" "$N2_JSON"; then
  _ok bud-31 "pack normal e identico byte a byte com MSR_TS fixo"
else
  _fail bud-31 "pack normal e identico byte a byte com MSR_TS fixo" \
    "diferencas entre $N1_MD/$N2_MD ou manifests"
fi
assert_json bud-32 "sem flag, manifest nao tem degrade nem dropped" "$N1_JSON" \
  '(has("degrade") | not) and ([.files[] | has("dropped")] | any | not)'

finish
