# helpers.sh — funcoes compartilhadas da suite de testes dos scripts msr-*
# Carregado via source pelos test-msr-*.sh. Sem dependencias alem de
# bash, jq, rg e git.

TESTS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "$TESTS_DIR/../scripts" && pwd)"
FIXTURES_DIR="$(cd "$TESTS_DIR/../fixtures" && pwd)"

PASS_COUNT=0
FAIL_COUNT=0

# Determinismo dos nomes de pack (pack-<ts>.md/json)
export MSR_TS="${MSR_TS:-1750000000}"

# Raiz temporaria: criada e limpa pelo runner (trap). Fallback para execucao
# standalone de um test file isolado.
if [[ -z "${MSR_TEST_TMPROOT:-}" ]]; then
  MSR_TEST_TMPROOT="$(mktemp -d)" || exit 1
  trap 'rm -rf "$MSR_TEST_TMPROOT"' EXIT
fi

_ok() {
  PASS_COUNT=$((PASS_COUNT + 1))
  echo "ok $1 $2"
}

_fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  echo "FAIL $1 $2"
  [[ -n "${3:-}" ]] && echo "  detalhe: $3"
}

# assert_eq <id> <descricao> <esperado> <obtido>
assert_eq() {
  local id="$1" desc="$2" exp="$3" got="$4"
  if [[ "$exp" == "$got" ]]; then
    _ok "$id" "$desc"
  else
    _fail "$id" "$desc" "esperado [$exp], obtido [$got]"
  fi
}

# assert_exit <id> <descricao> <exit_esperado> <exit_obtido>
assert_exit() {
  local id="$1" desc="$2" exp="$3" got="$4"
  if [[ "$exp" == "$got" ]]; then
    _ok "$id" "$desc"
  else
    _fail "$id" "$desc" "exit code esperado [$exp], obtido [$got]"
  fi
}

# assert_json <id> <descricao> <ficheiro.json> <expressao_jq>
# Passa se jq -e avaliar a expressao como verdadeira (truthy).
assert_json() {
  local id="$1" desc="$2" file="$3" expr="$4"
  if [[ ! -f "$file" ]]; then
    _fail "$id" "$desc" "ficheiro json inexistente: $file"
    return
  fi
  if jq -e "$expr" "$file" >/dev/null 2>&1; then
    _ok "$id" "$desc"
  else
    _fail "$id" "$desc" "expressao jq falhou: $expr (em $file)"
  fi
}

# assert_contains <id> <descricao> <ficheiro_ou_string> <texto>
# Se $3 for um ficheiro existente, procura nele; senao trata como string.
assert_contains() {
  local id="$1" desc="$2" hay="$3" needle="$4"
  local found=1
  if [[ -f "$hay" ]]; then
    grep -qF -- "$needle" "$hay" && found=0
  else
    printf '%s' "$hay" | grep -qF -- "$needle" && found=0
  fi
  if [[ $found -eq 0 ]]; then
    _ok "$id" "$desc"
  else
    _fail "$id" "$desc" "texto nao encontrado: [$needle]"
  fi
}

# assert_not_contains <id> <descricao> <ficheiro_ou_string> <texto>
assert_not_contains() {
  local id="$1" desc="$2" hay="$3" needle="$4"
  local found=1
  if [[ -f "$hay" ]]; then
    grep -qF -- "$needle" "$hay" && found=0
  else
    printf '%s' "$hay" | grep -qF -- "$needle" && found=0
  fi
  if [[ $found -ne 0 ]]; then
    _ok "$id" "$desc"
  else
    _fail "$id" "$desc" "texto proibido encontrado: [$needle]"
  fi
}

# setup_fixture_git — copia fixtures/nestjs-mini para tmpdir isolado,
# git init + add -A + commit -q (config local, sem tocar config do utilizador).
# Echo do path do repo. As fixtures originais nunca sao tocadas.
setup_fixture_git() {
  local d
  d="$(mktemp -d "$MSR_TEST_TMPROOT/repo.XXXXXX")" || return 1
  cp -R "$FIXTURES_DIR/nestjs-mini/." "$d/" || return 1
  (
    cd "$d" || exit 1
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
    git init -q -b main \
      && git -c user.email=msr-tests@local -c user.name=msr-tests add -A \
      && git -c user.email=msr-tests@local -c user.name=msr-tests commit -qm "fixture base"
  ) >/dev/null 2>&1 || return 1
  echo "$d"
}

# git_commit_all <repo> <mensagem> — stage + commit de tudo no repo de teste
git_commit_all() {
  local repo="$1" msg="$2"
  (
    cd "$repo" || exit 1
    export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
    git -c user.email=msr-tests@local -c user.name=msr-tests add -A \
      && git -c user.email=msr-tests@local -c user.name=msr-tests commit -qm "$msg"
  ) >/dev/null 2>&1
}

# extract_section <pack.md> <titulo_inicio> <titulo_fim> — recorta uma secao
# do pack markdown (do "## inicio" ate antes do "## fim"); imprime no stdout.
extract_section() {
  local md="$1" start="$2" end="$3"
  awk -v s="## $start" -v e="## $end" '
    $0 == s { on = 1 }
    $0 == e { on = 0 }
    on { print }
  ' "$md"
}

# finish — sumario do test file; exit 1 se houve falha
finish() {
  echo "# $(basename "${0:-test}") concluido: $PASS_COUNT ok, $FAIL_COUNT FAIL"
  [[ $FAIL_COUNT -eq 0 ]] && exit 0 || exit 1
}
