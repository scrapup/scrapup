#!/usr/bin/env bash
# test-msr-pack.sh — casos do msr-pack.sh (secoes, diff-first, sensiveis,
# binario, manifest, deletados, .gitignore)
set -u -o pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

PACK="$SCRIPTS_DIR/msr-pack.sh"

# --- setup: repo PR (feature vs main) -----------------------------------------
REPO="$(setup_fixture_git)" || { echo "FAIL pack-setup falha ao preparar fixture git"; finish; }
(
  cd "$REPO"
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
  git checkout -q -b feature
) || { echo "FAIL pack-setup falha ao criar branch feature"; finish; }

printf '\n// MARK_BIG alteracao\n' >> "$REPO/src/payment/big-file.service.ts"   # >=100 linhas, em base
printf '\n// MARK_PAY alteracao\n' >> "$REPO/src/payment/payment.service.ts"    # <100 linhas, em base
rm -f "$REPO/src/payment/lazy-helper.ts"                                        # deletado no branch
git_commit_all "$REPO" "alteracoes feature" || { echo "FAIL pack-setup falha ao commitar"; finish; }

jq -n '{files: ["src/payment/big-file.service.ts",
                "src/payment/payment.service.ts",
                "src/payment/lazy-helper.ts"],
        excluded: []}' > "$MSR_TEST_TMPROOT/pack-scope-pr.json"

OUT1="$MSR_TEST_TMPROOT/pack-out1"
res="$(bash "$PACK" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/pack-scope-pr.json" \
        --mode pr --base main --out "$OUT1" 2>&1)"
rc=$?
assert_exit pack-01 "modo pr executa com exit 0" 0 "$rc"

MD="$(printf '%s' "$res" | jq -r '.pack_md' 2>/dev/null)"
JSON="$(printf '%s' "$res" | jq -r '.pack_json' 2>/dev/null)"
if [[ ! -f "$MD" || ! -f "$JSON" ]]; then
  _fail pack-02 "pack_md e pack_json apontam para ficheiros existentes" "saida: $res"
  finish
fi
_ok pack-02 "pack_md e pack_json apontam para ficheiros existentes"

# --- 8 secoes na ordem ----------------------------------------------------------
sections="$(grep '^## ' "$MD" | sed 's/^## //' | paste -sd '|' -)"
assert_eq pack-03 "pack tem as 8 secoes na ordem canonica" \
  "Manifest|Diff|Arquivos do escopo|Dependencias 1-hop|Testes associados|Configuracao|Mapa de DI|Nao expandido" \
  "$sections"

# --- diff-first em modo pr (arquivo >=100 linhas -> diff_only) -------------------
assert_json pack-04 "arquivo >=100 linhas em base fica diff_only no manifest" "$JSON" \
  '[.files[] | select(.path == "src/payment/big-file.service.ts")] | .[0].diff_only == true'
assert_json pack-05 "arquivo <100 linhas continua integral no manifest" "$JSON" \
  '[.files[] | select(.path == "src/payment/payment.service.ts")] | .[0].diff_only == false'
assert_not_contains pack-06 "arquivo diff_only nao e renderizado integral" "$MD" \
  "### src/payment/big-file.service.ts"
assert_contains pack-07 "arquivo diff_only listado como apenas-no-diff" "$MD" \
  '`src/payment/big-file.service.ts` — diff_only (ver secao Diff)'
extract_section "$MD" "Diff" "Arquivos do escopo" > "$MSR_TEST_TMPROOT/pack-sec-diff.md"
assert_contains pack-08 "diff do arquivo diff_only presente na secao Diff" \
  "$MSR_TEST_TMPROOT/pack-sec-diff.md" "+// MARK_BIG alteracao"

# --- arquivo deletado: so no diff ------------------------------------------------
assert_json pack-09 "arquivo deletado marcado diff_only no manifest" "$JSON" \
  '[.files[] | select(.path == "src/payment/lazy-helper.ts")] | .[0].diff_only == true and .[0].bytes == 0'
assert_not_contains pack-10 "arquivo deletado nao e renderizado integral" "$MD" \
  "### src/payment/lazy-helper.ts"
assert_contains pack-11 "delecao visivel na secao Diff" \
  "$MSR_TEST_TMPROOT/pack-sec-diff.md" "-export function normalizeCurrency"

# --- manifest valido --------------------------------------------------------------
assert_json pack-12 "manifest tem as 6 secoes de metricas" "$JSON" \
  '.sections | keys_unsorted == ["diff", "files", "deps", "tests", "config", "di_map"]'
assert_json pack-13 "tokens_est = bytes/4 em todas as secoes" "$JSON" \
  '[.sections[] | .tokens_est == ((.bytes / 4) | floor)] | all'
assert_json pack-14 "total_tokens_est > 0 e igual a soma das secoes" "$JSON" \
  '.total_tokens_est > 0 and .total_tokens_est == ([.sections[].tokens_est] | add)'
assert_json pack-15 "tokens_est por arquivo = bytes/4" "$JSON" \
  '[.files[] | .tokens_est == ((.bytes / 4) | floor)] | all'

# --- sensivel nunca vaza -----------------------------------------------------------
jq -n '{files: [".env", "src/payment/payment.service.ts"], excluded: []}' \
  > "$MSR_TEST_TMPROOT/pack-scope-env.json"
OUT2="$MSR_TEST_TMPROOT/pack-out2"
res="$(bash "$PACK" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/pack-scope-env.json" \
        --mode validate --out "$OUT2" 2>&1)"
rc=$?
MD2="$(printf '%s' "$res" | jq -r '.pack_md' 2>/dev/null)"
JSON2="$(printf '%s' "$res" | jq -r '.pack_json' 2>/dev/null)"
assert_exit pack-16 "escopo com sensivel executa com exit 0" 0 "$rc"
assert_eq pack-17 "conteudo sensivel (segredo123) nunca vaza no pack" \
  "" "$(grep -F 'segredo123' "$MD2" 2>/dev/null)"
assert_json pack-18 "sensivel marcado excluded_sensitive no manifest" "$JSON2" \
  '[.files[] | select(.path == ".env")] | .[0].excluded_sensitive == true and .[0].tokens_est == 0'
assert_contains pack-19 "sensivel sinalizado nas flags do manifest md" "$MD2" \
  '`.env` — excluded: sensitive'

# --- binario -> exit 1 ----------------------------------------------------------------
printf 'BIN\x00\x01\x02DATA' > "$REPO/blob.bin"
git_commit_all "$REPO" "binario"
jq -n '{files: ["blob.bin"], excluded: []}' > "$MSR_TEST_TMPROOT/pack-scope-bin.json"
bash "$PACK" --repo "$REPO" --scope "$MSR_TEST_TMPROOT/pack-scope-bin.json" \
  --mode validate --out "$MSR_TEST_TMPROOT/pack-out3" >/dev/null 2>&1
assert_exit pack-20 "arquivo binario no escopo retorna exit 1" 1 "$?"

# --- .gitignore ganha .msr/ sem duplicar -----------------------------------------------
REPO3="$(setup_fixture_git)" || { echo "FAIL pack-setup3 falha ao preparar fixture git"; finish; }
jq -n '{files: ["src/cache/tokens.ts"], excluded: []}' > "$MSR_TEST_TMPROOT/pack-scope-gi.json"
bash "$PACK" --repo "$REPO3" --scope "$MSR_TEST_TMPROOT/pack-scope-gi.json" \
  --mode validate --out "$REPO3/.msr" >/dev/null 2>&1
rc1=$?
bash "$PACK" --repo "$REPO3" --scope "$MSR_TEST_TMPROOT/pack-scope-gi.json" \
  --mode validate --out "$REPO3/.msr" >/dev/null 2>&1
rc2=$?
assert_eq pack-21 "duas execucoes com --out .msr terminam com exit 0" "0|0" "$rc1|$rc2"
assert_eq pack-22 ".gitignore contem .msr/ exatamente uma vez" \
  "1" "$(grep -cxF '.msr/' "$REPO3/.gitignore" 2>/dev/null)"

finish
