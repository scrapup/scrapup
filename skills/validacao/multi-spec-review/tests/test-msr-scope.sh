#!/usr/bin/env bash
# test-msr-scope.sh — casos do msr-scope.sh (modos, exclusoes, erros)
set -u -o pipefail
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/helpers.sh"

SCOPE="$SCRIPTS_DIR/msr-scope.sh"

# --- setup: repo PR com um exemplar de cada categoria de exclusao -----------
REPO="$(setup_fixture_git)" || { echo "FAIL scope-setup falha ao preparar fixture git"; finish; }
(
  cd "$REPO"
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
  git checkout -q -b feature
) || { echo "FAIL scope-setup falha ao criar branch feature"; finish; }

printf '\n// alteracao de teste\n' >> "$REPO/src/payment/payment.service.ts"
printf '# notas\n' > "$REPO/NOTES.md"                       # doc
printf '{"lockfileVersion": 3}\n' > "$REPO/package-lock.json"  # lockfile
printf '{"qualquer": true}\n' > "$REPO/config-extra.json"   # config
printf '\n' >> "$REPO/tsconfig.json"                        # config permitida
printf '// alteracao jest\n' >> "$REPO/jest.config.js"      # config permitida
printf 'fake-png\n' > "$REPO/logo.png"                      # asset
mkdir -p "$REPO/dist"
printf 'gerado\n' > "$REPO/dist/gen.js"                     # generated
printf 'EXTRA_SECRET=abc\n' >> "$REPO/.env"                 # sensitive
printf 'fake-pem\n' > "$REPO/private.pem"                   # sensitive
git_commit_all "$REPO" "alteracoes feature" || { echo "FAIL scope-setup falha ao commitar feature"; finish; }

# --- modo pr -----------------------------------------------------------------
out="$(bash "$SCOPE" --mode pr --repo "$REPO" --base main --json 2>&1)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/scope-pr.json"
PR_JSON="$MSR_TEST_TMPROOT/scope-pr.json"

assert_exit  scope-01 "modo pr executa com exit 0" 0 "$rc"
assert_json  scope-02 "modo pr inclui ficheiro de codigo alterado" "$PR_JSON" \
  '.files | index("src/payment/payment.service.ts") != null'
assert_json  scope-03 "tsconfig.json nao e excluido como config" "$PR_JSON" \
  '(.files | index("tsconfig.json") != null) and ([.excluded[] | select(.file == "tsconfig.json")] | length == 0)'
assert_json  scope-04 "jest.config.js nao e excluido como config" "$PR_JSON" \
  '.files | index("jest.config.js") != null'
assert_json  scope-05 "markdown excluido com reason doc" "$PR_JSON" \
  '[.excluded[] | select(.file == "NOTES.md" and .reason == "doc")] | length == 1'
assert_json  scope-06 "package-lock.json excluido com reason lockfile" "$PR_JSON" \
  '[.excluded[] | select(.file == "package-lock.json" and .reason == "lockfile")] | length == 1'
assert_json  scope-07 "json generico excluido com reason config" "$PR_JSON" \
  '[.excluded[] | select(.file == "config-extra.json" and .reason == "config")] | length == 1'
assert_json  scope-08 "png excluido com reason asset" "$PR_JSON" \
  '[.excluded[] | select(.file == "logo.png" and .reason == "asset")] | length == 1'
assert_json  scope-09 "dist/ excluido com reason generated" "$PR_JSON" \
  '[.excluded[] | select(.file == "dist/gen.js" and .reason == "generated")] | length == 1'
assert_json  scope-10 ".env e .pem excluidos com reason sensitive" "$PR_JSON" \
  '([.excluded[] | select(.file == ".env" and .reason == "sensitive")] | length == 1)
   and ([.excluded[] | select(.file == "private.pem" and .reason == "sensitive")] | length == 1)'

# --- modo validate -----------------------------------------------------------
out="$(bash "$SCOPE" --mode validate --repo "$REPO" \
        --files "src/payment/payment.service.ts,README.md" --json 2>&1)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/scope-val.json"
VAL_JSON="$MSR_TEST_TMPROOT/scope-val.json"

assert_exit scope-11 "modo validate com --files executa com exit 0" 0 "$rc"
assert_json scope-12 "modo validate respeita lista explicita e exclui doc" "$VAL_JSON" \
  '(.files == ["src/payment/payment.service.ts"])
   and ([.excluded[] | select(.file == "README.md" and .reason == "doc")] | length == 1)'

out="$(bash "$SCOPE" --mode validate --repo "$REPO" --json 2>&1)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/scope-val2.json"
assert_exit scope-13 "modo validate sem --files (HEAD~1..HEAD) executa com exit 0" 0 "$rc"
assert_json scope-14 "modo validate sem --files cobre o ultimo commit" \
  "$MSR_TEST_TMPROOT/scope-val2.json" \
  '.files | index("src/payment/payment.service.ts") != null'

# --- lista vazia -> files:[] exit 0 -------------------------------------------
REPO2="$(setup_fixture_git)" || { echo "FAIL scope-setup2 falha ao preparar fixture git"; finish; }
out="$(bash "$SCOPE" --mode pr --repo "$REPO2" --base main --json 2>&1)"
rc=$?
echo "$out" > "$MSR_TEST_TMPROOT/scope-empty.json"
assert_exit scope-15 "diff vazio executa com exit 0" 0 "$rc"
assert_json scope-16 "diff vazio produz files:[] e excluded:[]" \
  "$MSR_TEST_TMPROOT/scope-empty.json" '.files == [] and .excluded == []'

# --- erros --------------------------------------------------------------------
bash "$SCOPE" --mode pr --repo "$REPO" --base ref-inexistente --json >/dev/null 2>&1
assert_exit scope-17 "base ref invalida retorna exit 1" 1 "$?"

NOGIT="$(mktemp -d "$MSR_TEST_TMPROOT/nogit.XXXXXX")"
bash "$SCOPE" --mode pr --repo "$NOGIT" --base main --json >/dev/null 2>&1
assert_exit scope-18 "repo nao-git retorna exit 1" 1 "$?"

finish
