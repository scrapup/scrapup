#!/usr/bin/env bash
# msr-pack.sh — monta o pack de contexto (md + manifest json) para o multi-spec-review
# Saida (stdout): {"pack_md": "<path>", "pack_json": "<path>"}
set -u -o pipefail

MODE=""
REPO=""
BASE="main"
SCOPE=""
OUT=""
DEGRADE=""
DROP=""
BATCH_SIZE=""
SUFFIX=""
LIMIT_DEFAULT=120000

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

err() { echo "msr-pack: $*" >&2; }

usage() {
  cat <<'EOF'
Usage: msr-pack.sh --repo <path> --scope <scope.json> --mode pr|validate --out <dir> [--base <ref>]
  --repo <path>     repositorio alvo (git valido)
  --scope <json>    saida do msr-scope.sh ({"files": [...], "excluded": [...]})
  --mode pr         diff = git diff -U15 origin/{base}...HEAD (fallback {base}...HEAD); conteudo diff-first
  --mode validate   diff = git diff -U15 HEAD~1..HEAD (se houver); conteudo integral
  --out <dir>       directorio de saida (pack-<ts>.md + pack-<ts>.json)
  --base <ref>      ref base para modo pr (default: main)
  --degrade <acao>  re-gera o pack aplicando UMA acao de degradacao de orcamento:
                      diff-first     forca diff-only para todos os arquivos nao-novos
                                     (com base git); novos/sem base continuam integrais
                      drop-tests     substitui a secao Testes associados por aviso
                      drop-files     remove arquivos do escopo (requer --drop)
                      split-batches  particiona o escopo em K packs (requer --batch-size);
                                     stdout: {"packs": [{"pack_md","pack_json"}]}
                    Acoes NAO combinam: uma por invocacao (orquestrador re-verifica).
  --drop <a,b,c>    lista csv de arquivos a remover (apenas com --degrade drop-files)
  --batch-size <n>  tokens max por lote (apenas com --degrade split-batches)
  --suffix <s>      sufixo interno do nome do pack (uso interno do split-batches)
Env: MSR_TS substitui o epoch usado no nome dos ficheiros (testes deterministicos).
Exit codes: 0 ok | 1 erro de input/git/ficheiro ilegivel | 2 dependencia ausente
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --mode) MODE="${2:-}"; shift 2 ;;
      --repo) REPO="${2:-}"; shift 2 ;;
      --scope) SCOPE="${2:-}"; shift 2 ;;
      --out) OUT="${2:-}"; shift 2 ;;
      --base) BASE="${2:-}"; shift 2 ;;
      --degrade) DEGRADE="${2:-}"; shift 2 ;;
      --drop) DROP="${2:-}"; shift 2 ;;
      --batch-size) BATCH_SIZE="${2:-}"; shift 2 ;;
      --suffix) SUFFIX="${2:-}"; shift 2 ;;
      -h|--help) usage; exit 0 ;;
      *) err "flag desconhecida: $1"; usage; exit 1 ;;
    esac
  done
}

preflight() {
  command -v git >/dev/null 2>&1 || { err "git ausente no PATH. Instale com: brew install git (macOS) ou apt-get install git (Linux)."; exit 2; }
  command -v jq >/dev/null 2>&1 || { err "jq ausente no PATH. Instale com: brew install jq (macOS) ou apt-get install jq (Linux)."; exit 2; }
  command -v rg >/dev/null 2>&1 || { err "rg ausente no PATH. Instale com: brew install ripgrep (macOS) ou apt-get install ripgrep (Linux)."; exit 2; }

  case "$MODE" in
    pr|validate) ;;
    "") err "--mode obrigatorio (pr|validate)."; usage; exit 1 ;;
    *) err "--mode invalido: $MODE (esperado: pr|validate)."; exit 1 ;;
  esac

  [[ -n "$REPO" ]] || { err "--repo obrigatorio."; usage; exit 1; }
  [[ -d "$REPO" ]] || { err "--repo nao e um directorio: $REPO"; exit 1; }
  git -C "$REPO" rev-parse --is-inside-work-tree >/dev/null 2>&1 \
    || { err "--repo nao e um repositorio git valido: $REPO"; exit 1; }

  [[ -n "$SCOPE" ]] || { err "--scope obrigatorio."; usage; exit 1; }
  [[ -r "$SCOPE" ]] || { err "--scope nao e legivel: $SCOPE"; exit 1; }
  jq -e '.files and (.files | type == "array")' "$SCOPE" >/dev/null 2>&1 \
    || { err "--scope invalido: esperado JSON com .files array (saida do msr-scope.sh): $SCOPE"; exit 1; }

  [[ -n "$OUT" ]] || { err "--out obrigatorio."; usage; exit 1; }
  mkdir -p "$OUT" 2>/dev/null || { err "nao foi possivel criar o directorio de saida: $OUT"; exit 1; }

  case "$DEGRADE" in
    ""|diff-first|drop-tests|drop-files|split-batches) ;;
    *) err "acao de degradacao desconhecida: $DEGRADE (esperado: diff-first|drop-tests|drop-files|split-batches)."; exit 1 ;;
  esac
  if [[ "$DEGRADE" == "drop-files" && -z "$DROP" ]]; then
    err "--degrade drop-files requer --drop \"<lista,csv>\"."; exit 1
  fi
  if [[ -n "$DROP" && "$DEGRADE" != "drop-files" ]]; then
    err "--drop so e valido com --degrade drop-files."; exit 1
  fi
  if [[ "$DEGRADE" == "split-batches" ]]; then
    [[ "$BATCH_SIZE" =~ ^[0-9]+$ && "$BATCH_SIZE" -gt 0 ]] \
      || { err "--degrade split-batches requer --batch-size <N_tokens> (inteiro positivo)."; exit 1; }
  fi
  if [[ -n "$BATCH_SIZE" && "$DEGRADE" != "split-batches" ]]; then
    err "--batch-size so e valido com --degrade split-batches."; exit 1
  fi
}

# tokens estimados = bytes/4 (divisao inteira, contrato do manifest)
tok() { echo $(( $1 / 4 )); }

# Padroes sensiveis (case-insensitive no basename) — mesmo criterio do msr-scope.sh
is_sensitive() {
  local lower
  lower="$(printf '%s' "${1##*/}" | tr '[:upper:]' '[:lower:]')"
  case "$lower" in
    .env*|*.pem|*key*|*credential*|*.secret*) return 0 ;;
  esac
  return 1
}

# Texto vs binario: ficheiro vazio conta como texto; grep -I detecta binario
is_binary() {
  local p="$1"
  [[ -s "$p" ]] || return 1
  LC_ALL=C grep -qI . "$p" 2>/dev/null && return 1
  return 0
}

# Verifica se um path existe na base do diff (modo pr). Retorna 0 se existe.
in_base() {
  git -C "$REPO_ABS" cat-file -e "$MERGE_BASE:$1" 2>/dev/null
}

# Renderiza um ficheiro integral com conteudo numerado (cat -n) em bloco de codigo
render_file() {
  printf '### %s\n\n' "$1"
  printf '````\n'
  cat -n "$REPO_ABS/$1"
  printf '````\n\n'
}

# Verifica se $1 esta na lista newline-delimited $2
in_list() {
  printf '%s' "$2" | grep -qxF "$1"
}

ensure_gitignore() {
  case "$OUT_ABS" in
    "$REPO_ABS/.msr"|"$REPO_ABS/.msr/"*)
      local gi="$REPO_ABS/.gitignore"
      if [[ -f "$gi" ]] && grep -qxF -e '.msr/' -e '.msr' "$gi"; then
        return 0
      fi
      printf '.msr/\n' >> "$gi" || { err "nao foi possivel actualizar o .gitignore: $gi"; exit 1; }
      ;;
  esac
}

resolve_diff_range() {
  DIFF_RANGE=""
  DIFF_BASE_REF=""
  MERGE_BASE=""
  if [[ "$MODE" == "pr" ]]; then
    if git -C "$REPO_ABS" rev-parse --verify --quiet "origin/$BASE" >/dev/null 2>&1; then
      DIFF_BASE_REF="origin/$BASE"
    elif git -C "$REPO_ABS" rev-parse --verify --quiet "$BASE" >/dev/null 2>&1; then
      DIFF_BASE_REF="$BASE"
    else
      err "base ref nao encontrada: nem origin/$BASE nem $BASE existem no repo $REPO_ABS."
      exit 1
    fi
    DIFF_RANGE="$DIFF_BASE_REF...HEAD"
    MERGE_BASE="$(git -C "$REPO_ABS" merge-base "$DIFF_BASE_REF" HEAD 2>/dev/null)" || MERGE_BASE="$DIFF_BASE_REF"
    [[ -n "$MERGE_BASE" ]] || MERGE_BASE="$DIFF_BASE_REF"
  else
    if git -C "$REPO_ABS" rev-parse --verify --quiet "HEAD~1" >/dev/null 2>&1; then
      DIFF_BASE_REF="HEAD~1"
      DIFF_RANGE="HEAD~1..HEAD"
      MERGE_BASE="$DIFF_BASE_REF"
    fi
  fi
}

# Classifica cada ficheiro do escopo e acumula metadados.
# Preenche: FILE_META_NL (path\tlines\tbytes\ttokens\tdiff_only\tsensitive\tdropped),
#           NONSENS_NL, INTEGRAL_NL, DIFFONLY_NL, SENSITIVE_NL, DROPPED_NL
classify_files() {
  FILE_META_NL=""
  NONSENS_NL=""
  INTEGRAL_NL=""
  DIFFONLY_NL=""
  SENSITIVE_NL=""
  DROPPED_NL=""
  local f lines bytes tokens diff_only sensitive dropped abs
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    lines=0; bytes=0; diff_only=0; sensitive=0; dropped=0
    if [[ -n "$DROP_NL" ]] && in_list "$f" "$DROP_NL"; then
      # degrade drop-files: fora de TODAS as seccoes; marcado no manifest
      dropped=1
      DROPPED_NL+="$f"$'\n'
      if [[ -f "$REPO_ABS/$f" && -r "$REPO_ABS/$f" ]]; then
        lines="$(wc -l < "$REPO_ABS/$f" | tr -d '[:space:]')"
        bytes="$(wc -c < "$REPO_ABS/$f" | tr -d '[:space:]')"
      fi
    elif is_sensitive "$f"; then
      sensitive=1
      SENSITIVE_NL+="$f"$'\n'
    elif [[ ! -e "$REPO_ABS/$f" ]]; then
      # removido do working tree: aparece apenas no Diff
      diff_only=1
      NONSENS_NL+="$f"$'\n'
      DIFFONLY_NL+="$f"$'\n'
    else
      abs="$REPO_ABS/$f"
      [[ -r "$abs" ]] || { err "ficheiro ilegivel no escopo: $f"; echo "$f" >&2; exit 1; }
      if is_binary "$abs"; then
        err "ficheiro binario no escopo (nao-texto): $f"
        echo "$f" >&2
        exit 1
      fi
      lines="$(wc -l < "$abs" | tr -d '[:space:]')"
      bytes="$(wc -c < "$abs" | tr -d '[:space:]')"
      NONSENS_NL+="$f"$'\n'
      if [[ "$DEGRADE" == "diff-first" && -n "$MERGE_BASE" ]] && in_base "$f"; then
        # degrade diff-first: todo arquivo nao-novo (com base git) vira diff-only,
        # mesmo em modo validate; novos/sem base continuam integrais
        diff_only=1
        DIFFONLY_NL+="$f"$'\n'
      elif [[ "$MODE" == "pr" ]] && (( lines >= 100 )) && in_base "$f"; then
        diff_only=1
        DIFFONLY_NL+="$f"$'\n'
      else
        INTEGRAL_NL+="$f"$'\n'
      fi
    fi
    tokens="$(tok "$bytes")"
    FILE_META_NL+="$f"$'\t'"$lines"$'\t'"$bytes"$'\t'"$tokens"$'\t'"$diff_only"$'\t'"$sensitive"$'\t'"$dropped"$'\n'
  done <<<"$SCOPE_FILES"
}

build_diff_section() {
  local paths=() f diff_out rc
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    paths+=("$f")
  done <<<"$NONSENS_NL"

  {
    echo "## Diff"
    echo
    if [[ ${#paths[@]} -eq 0 ]]; then
      echo "_Sem ficheiros elegiveis para diff._"
      echo
    elif [[ -z "$DIFF_RANGE" ]]; then
      echo "_sem diff (lista explicita)_"
      echo
    else
      diff_out="$(git -C "$REPO_ABS" diff -U15 "$DIFF_RANGE" -- "${paths[@]}" 2>/dev/null)"
      rc=$?
      if [[ "$MODE" == "pr" && $rc -ne 0 ]]; then
        err "git diff falhou para o range $DIFF_RANGE."
        exit 1
      fi
      if [[ -n "$diff_out" ]]; then
        printf '````diff\n%s\n````\n\n' "$diff_out"
      elif [[ "$MODE" == "pr" ]]; then
        echo "_Sem alteracoes no range $DIFF_RANGE para os ficheiros do escopo._"
        echo
      else
        echo "_sem diff (lista explicita)_"
        echo
      fi
    fi
  } > "$TMPD/sec_diff.md"
}

build_files_section() {
  local f
  {
    echo "## Arquivos do escopo"
    echo
    if [[ -z "$INTEGRAL_NL" && -z "$DIFFONLY_NL" ]]; then
      echo "_Nenhum ficheiro elegivel no escopo._"
      echo
    fi
    while IFS= read -r f; do
      [[ -n "$f" ]] || continue
      render_file "$f"
    done <<<"$INTEGRAL_NL"
    if [[ -n "$DIFFONLY_NL" ]]; then
      echo "Apenas no Diff (diff-first):"
      echo
      while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        echo "- \`$f\` — diff_only (ver secao Diff)"
      done <<<"$DIFFONLY_NL"
      echo
    fi
  } > "$TMPD/sec_files.md"
}

# Carrega baseUrl e paths do tsconfig.json do repo alvo (uma vez).
# Preenche: TS_BASEURL, TS_PATHS_NL (linhas "padrao\talvo")
load_tsconfig_paths() {
  TS_BASEURL="."
  TS_PATHS_NL=""
  local tsc="$REPO_ABS/tsconfig.json"
  [[ -f "$tsc" ]] || return 0
  TS_BASEURL="$(jq -r '.compilerOptions.baseUrl // "."' "$tsc" 2>/dev/null)" || TS_BASEURL="."
  [[ -n "$TS_BASEURL" && "$TS_BASEURL" != "null" ]] || TS_BASEURL="."
  TS_PATHS_NL="$(jq -r '(.compilerOptions.paths // {}) | to_entries[] | "\(.key)\t\(.value[0])"' "$tsc" 2>/dev/null)" || TS_PATHS_NL=""
}

# Normaliza um path relativo ao repo (resolve ./ e ../) se o ficheiro existir
# e estiver dentro do repo. Ecoa o path repo-relativo normalizado.
norm_repo_path() {
  local cand="$1" d b
  [[ -f "$REPO_ABS/$cand" ]] || return 1
  d="$(cd "$REPO_ABS" && cd "$(dirname "$cand")" 2>/dev/null && pwd)" || return 1
  case "$d" in
    "$REPO_ABS"|"$REPO_ABS"/*) ;;
    *) return 1 ;;
  esac
  b="$(basename "$cand")"
  if [[ "$d" == "$REPO_ABS" ]]; then
    printf '%s\n' "$b"
  else
    printf '%s/%s\n' "${d#"$REPO_ABS"/}" "$b"
  fi
}

# Tenta resolver um path base com as extensoes .ts, .tsx e /index.ts
try_with_ext() {
  local base="$1" c
  base="${base#./}"
  for c in "$base" "$base.ts" "$base.tsx" "$base/index.ts"; do
    norm_repo_path "$c" && return 0
  done
  return 1
}

# Casa um specifier com compilerOptions.paths; ecoa o path base (sem extensao)
# ja combinado com o baseUrl. Retorna 1 se nenhum padrao casar.
match_alias() {
  local spec="$1" pat tgt prefix rest base=""
  [[ -n "$TS_PATHS_NL" ]] || return 1
  while IFS=$'\t' read -r pat tgt; do
    [[ -n "$pat" && -n "$tgt" ]] || continue
    if [[ "$pat" == *"*" ]]; then
      prefix="${pat%\*}"
      case "$spec" in
        "$prefix"*) rest="${spec#"$prefix"}"; base="${tgt%\*}$rest"; break ;;
      esac
    elif [[ "$spec" == "$pat" ]]; then
      base="$tgt"; break
    fi
  done <<<"$TS_PATHS_NL"
  [[ -n "$base" ]] || return 1
  case "$TS_BASEURL" in
    .|./|"") ;;
    *) base="${TS_BASEURL%/}/$base" ;;
  esac
  printf '%s\n' "$base"
}

# Extrai specifiers de import de um ficheiro do escopo.
# Saida: linhas "static\t<spec>" e "dynamic\t<spec>".
extract_imports() {
  local abs="$REPO_ABS/$1"
  rg -N -o "^[[:space:]]*(import|export)[[:space:]].*[[:space:]]from[[:space:]]*['\"]([^'\"]+)['\"]" \
    -r $'static\t$2' "$abs" 2>/dev/null
  rg -N -o "\bimport\([[:space:]]*['\"]([^'\"]+)['\"][[:space:]]*\)" \
    -r $'dynamic\t$1' "$abs" 2>/dev/null
  return 0
}

# Extrai assinaturas exportadas de um ficheiro (nunca corpos):
# - linhas export const|let|var; assinatura de export function (corte no "{")
# - blocos completos de export interface/enum e export type (multilinha)
# - export class: linha da classe + membros publicos sem corpo (corte no "{")
# - decorators imediatamente acima do export
extract_signatures() {
  awk '
    function trimr(s) { sub(/[[:space:]]+$/, "", s); return s }
    function cutbrace(s,  i) { i = index(s, "{"); if (i > 0) { s = substr(s, 1, i - 1) } return trimr(s) }
    function nbr(s,  t, o, c) { t = s; o = gsub(/{/, "", t); t = s; c = gsub(/}/, "", t); return o - c }
    function flushdec(  i) { for (i = 1; i <= ndec; i++) print dec[i]; ndec = 0 }
    BEGIN { ndec = 0; inblock = 0; intype = 0; inclass = 0; pendclass = 0; infunc = 0; depth = 0 }
    inblock == 1 {
      print trimr($0)
      depth += nbr($0)
      if (depth <= 0) { inblock = 0; print "" }
      next
    }
    intype == 1 {
      print trimr($0)
      depth += nbr($0)
      if (depth <= 0 && $0 ~ /;[[:space:]]*$/) { intype = 0; print "" }
      next
    }
    infunc == 1 {
      if (index($0, "{") > 0) { print cutbrace($0); print ""; infunc = 0 }
      else { print trimr($0) }
      next
    }
    pendclass == 1 {
      depth += nbr($0)
      if (depth >= 1) { pendclass = 0; inclass = 1 }
      next
    }
    inclass == 1 {
      d0 = depth
      depth += nbr($0)
      if (depth <= 0) { print "}"; print ""; inclass = 0; next }
      if (d0 == 1) {
        line = $0
        sub(/^[[:space:]]+/, "", line)
        if (line ~ /^(private[[:space:]]|private$|#)/) next
        if (line ~ /^[}\/*)]/) next
        if (line ~ /^(public|protected|static|async|readonly|get|set|abstract|override)[[:space:]]/ ||
            line ~ /^constructor[[:space:]]*\(/ ||
            line ~ /^[A-Za-z_$][A-Za-z0-9_$]*[?!]?[[:space:]]*[(:<=]/) {
          print "  " cutbrace(line)
        }
      }
      next
    }
    /^[[:space:]]*@[A-Za-z_$]/ { ndec++; dec[ndec] = trimr($0); next }
    /^[[:space:]]*export[[:space:]]+(declare[[:space:]]+)?(const[[:space:]]+)?(interface|enum)[[:space:]]/ {
      flushdec()
      print trimr($0)
      depth = nbr($0)
      if (depth >= 1) { inblock = 1 } else { print "" }
      next
    }
    /^[[:space:]]*export[[:space:]]+(declare[[:space:]]+)?(default[[:space:]]+)?(abstract[[:space:]]+)?class[[:space:]]/ {
      flushdec()
      if (index($0, "{") > 0) {
        print cutbrace($0) " {"
        depth = nbr($0)
        if (depth >= 1) { inclass = 1 } else { print "}"; print "" }
      } else {
        print trimr($0) " {"
        depth = 0
        pendclass = 1
      }
      next
    }
    /^[[:space:]]*export[[:space:]]+(declare[[:space:]]+)?type[[:space:]]/ {
      flushdec()
      print trimr($0)
      depth = nbr($0)
      if (depth <= 0 && $0 ~ /;[[:space:]]*$/) { print "" } else { intype = 1 }
      next
    }
    /^[[:space:]]*export[[:space:]]+(declare[[:space:]]+)?(default[[:space:]]+)?(async[[:space:]]+)?function[[:space:]*]/ {
      flushdec()
      if (index($0, "{") > 0) { print cutbrace($0); print "" }
      else { print trimr($0); infunc = 1 }
      next
    }
    /^[[:space:]]*export[[:space:]]+(declare[[:space:]]+)?(const|let|var)[[:space:]]/ {
      flushdec()
      print trimr($0)
      print ""
      next
    }
    { ndec = 0 }
  ' "$1"
}

# Expansao 1-hop por assinaturas. Preenche:
#   DEPS_NL    — dependencias resolvidas (repo-relativas, dedup, fora do escopo)
#   NOTEXP_NL  — linhas "origem\timport\tmotivo" (nao expandidos)
build_deps_section() {
  DEPS_NL=""
  NOTEXP_NL=""
  local f kind spec resolved motivo alias_base row
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    [[ -e "$REPO_ABS/$f" ]] || continue
    while IFS=$'\t' read -r kind spec; do
      [[ -n "$spec" ]] || continue
      resolved=""
      motivo=""
      case "$spec" in
        ./*|../*)
          resolved="$(try_with_ext "$(dirname "$f")/$spec")" || resolved=""
          if [[ -z "$resolved" ]]; then
            if [[ "$kind" == "dynamic" ]]; then motivo="dinamico"; else motivo="nao-encontrado"; fi
          fi
          ;;
        *)
          alias_base="$(match_alias "$spec")" || alias_base=""
          if [[ -n "$alias_base" ]]; then
            resolved="$(try_with_ext "$alias_base")" || resolved=""
            [[ -n "$resolved" ]] || motivo="alias-desconhecido"
          else
            motivo="externo"
          fi
          if [[ -z "$resolved" && "$kind" == "dynamic" ]]; then motivo="dinamico"; fi
          ;;
      esac
      if [[ -n "$resolved" ]] && is_sensitive "$resolved"; then
        motivo="sensivel"
        resolved=""
      fi
      if [[ -n "$resolved" ]]; then
        in_list "$resolved" "$SCOPE_FILES"$'\n' && continue
        in_list "$resolved" "$DEPS_NL" && continue
        DEPS_NL+="$resolved"$'\n'
      else
        row="$f"$'\t'"$spec"$'\t'"$motivo"
        in_list "$row" "$NOTEXP_NL" || NOTEXP_NL+="$row"$'\n'
      fi
    done < <(extract_imports "$f")
  done <<<"$NONSENS_NL"

  DEPS_COUNT="$(printf '%s' "$DEPS_NL" | grep -c . | tr -d '[:space:]')"
  NOTEXP_COUNT="$(printf '%s' "$NOTEXP_NL" | grep -c . | tr -d '[:space:]')"

  {
    echo "## Dependencias 1-hop"
    echo
    if [[ -z "$DEPS_NL" ]]; then
      echo "_Nenhuma dependencia 1-hop a expandir._"
      echo
    else
      while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        printf '### %s\n\n' "$f"
        printf '````ts\n'
        extract_signatures "$REPO_ABS/$f"
        printf '````\n\n'
      done <<<"$(printf '%s' "$DEPS_NL" | sort)"
    fi
  } > "$TMPD/sec_deps.md"
}

build_tests_section() {
  local f stem cand bn matches m
  TESTS_NL=""
  if [[ "$DEGRADE" == "drop-tests" ]]; then
    {
      echo "## Testes associados"
      echo
      echo "_Testes associados removidos por decisao de orcamento._"
      echo
    } > "$TMPD/sec_tests.md"
    return 0
  fi
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    [[ "$f" == *.ts ]] || continue
    [[ -e "$REPO_ABS/$f" ]] || continue
    stem="${f%.ts}"
    for cand in "$stem.spec.ts" "$stem.test.ts"; do
      [[ -f "$REPO_ABS/$cand" ]] || continue
      is_sensitive "$cand" && continue
      in_list "$cand" "$SCOPE_FILES"$'\n' && continue
      in_list "$cand" "$TESTS_NL" && continue
      TESTS_NL+="$cand"$'\n'
    done
    bn="$(basename "$f" .ts)"
    matches="$(cd "$REPO_ABS" && rg -l -F "$bn" -g '*.spec.ts' -g '*.test.ts' . 2>/dev/null | sed 's|^\./||' | head -3)"
    while IFS= read -r m; do
      [[ -n "$m" ]] || continue
      [[ -f "$REPO_ABS/$m" ]] || continue
      is_sensitive "$m" && continue
      in_list "$m" "$SCOPE_FILES"$'\n' && continue
      in_list "$m" "$TESTS_NL" && continue
      TESTS_NL+="$m"$'\n'
    done <<<"$matches"
  done <<<"$NONSENS_NL"

  {
    echo "## Testes associados"
    echo
    if [[ -z "$TESTS_NL" ]]; then
      echo "_Nenhum teste associado encontrado._"
      echo
    else
      while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        render_file "$f"
      done <<<"$TESTS_NL"
    fi
  } > "$TMPD/sec_tests.md"
}

build_config_section() {
  local f d dirs_nl="" tree_out found_jest=0
  {
    echo "## Configuracao"
    echo

    if [[ -f "$REPO_ABS/tsconfig.json" ]]; then
      render_file "tsconfig.json"
    else
      echo "- tsconfig.json: ausente na raiz do repo"
      echo
    fi

    for f in "$REPO_ABS"/jest.config.*; do
      [[ -e "$f" ]] || continue
      found_jest=1
      render_file "${f#"$REPO_ABS"/}"
    done
    if [[ $found_jest -eq 0 ]]; then
      echo "- jest.config.*: ausente na raiz do repo"
      echo
    fi

    if [[ -f "$REPO_ABS/package.json" ]]; then
      echo "### package.json (dependencies, devDependencies, scripts)"
      echo
      printf '````json\n'
      jq '{dependencies: (.dependencies // {}), devDependencies: (.devDependencies // {}), scripts: (.scripts // {})}' \
        "$REPO_ABS/package.json" 2>/dev/null \
        || echo '{"erro": "package.json ilegivel ou invalido"}'
      printf '````\n\n'
    else
      echo "- package.json: ausente na raiz do repo"
      echo
    fi

    while IFS= read -r f; do
      [[ -n "$f" ]] || continue
      d="$(dirname "$f")"
      in_list "$d" "$dirs_nl" && continue
      dirs_nl+="$d"$'\n'
    done <<<"$NONSENS_NL"

    echo "### Estrutura de diretorios (escopo, profundidade 3)"
    echo
    tree_out=""
    while IFS= read -r d; do
      [[ -n "$d" ]] || continue
      [[ -d "$REPO_ABS/$d" ]] || continue
      tree_out+="$(find "$REPO_ABS/$d" -maxdepth 3 -type f 2>/dev/null | sed "s|^$REPO_ABS/||")"$'\n'
    done <<<"$dirs_nl"
    tree_out="$(printf '%s' "$tree_out" | while IFS= read -r f; do
      [[ -n "$f" ]] || continue
      is_sensitive "$f" && continue
      if [[ -n "$DROP_NL" ]]; then in_list "$f" "$DROP_NL" && continue; fi
      echo "$f"
    done | sort -u)"
    if [[ -n "$tree_out" ]]; then
      printf '````\n%s\n````\n\n' "$tree_out"
    else
      echo "_Sem diretorios de escopo no working tree._"
      echo
    fi
  } > "$TMPD/sec_config.md"
}

build_di_section() {
  local di_script="$SCRIPT_DIR/msr-di-map.sh" di_out rc table
  {
    echo "## Mapa de DI"
    echo
    if [[ ! -f "$di_script" ]]; then
      echo "_mapa de DI indisponivel: script nao encontrado ($di_script)_"
      echo
    else
      di_out="$(bash "$di_script" --repo "$REPO_ABS" --scope "$SCOPE" --json 2>/dev/null)"
      rc=$?
      if [[ $rc -ne 0 ]]; then
        echo "_mapa de DI indisponivel: msr-di-map.sh saiu com codigo ${rc}_"
        echo
      else
        # Schema do msr-di-map.sh: {"tokens": [{token, kind, used_at, defined_at,
        # provided_at, implementation, status}], "consumers": [{token, used_at}]}
        table="$(printf '%s' "$di_out" | jq -r '
          (.tokens // [])
          | if length == 0 then "_Nenhuma entrada no mapa de DI._"
            else (["| Token | Usado em | Definido em | Provido em | Implementacao | Status |",
                   "| --- | --- | --- | --- | --- | --- |"]
                  + map("| \(.token // "-") | \(.used_at // "-") | \(.defined_at // "-") | \(.provided_at // "-") | \(.implementation // "-") | \(.status // "-") |"))
                 | join("\n")
            end' 2>/dev/null)"
        if [[ -z "$table" ]]; then
          echo "_mapa de DI indisponivel: saida do msr-di-map.sh nao e JSON valido_"
          echo
        else
          printf '%s\n\n' "$table"
        fi
      fi
    fi
  } > "$TMPD/sec_di.md"
}

build_nonexpanded_section() {
  local origem imp motivo
  {
    echo "## Nao expandido"
    echo
    if [[ -z "$NOTEXP_NL" ]]; then
      echo "_Todos os imports do escopo foram expandidos ou ja estao no escopo._"
      echo
    else
      echo "| Origem (arquivo do escopo) | Import | Motivo |"
      echo "| --- | --- | --- |"
      while IFS=$'\t' read -r origem imp motivo; do
        [[ -n "$origem" ]] || continue
        echo "| \`$origem\` | \`$imp\` | $motivo |"
      done <<<"$(printf '%s' "$NOTEXP_NL" | sort)"
      echo
    fi
  } > "$TMPD/sec_nonexp.md"
}

# --- degrade split-batches ------------------------------------------------
# Particiona o escopo em K lotes onde cada pack (manifest completo, incluindo
# overhead fixo de diff/config/di) fica <= --batch-size. Estrategia:
#   1. particao inicial greedy first-fit por tokens_est decrescente;
#   2. refinamento: cada lote candidato e medido com um pack de tentativa real;
#      se exceder o limite e tiver >1 arquivo, e bissectado (LPT por tokens)
#      ate caber ou virar lote unitario (que recebe oversize: true).
# Saida (stdout): {"packs": [{"pack_md","pack_json"}]}

# tokens_est de um path do escopo (consulta SB_PATHS/SB_TOKS)
sb_tok_of() {
  local p="$1" i=0
  while (( i < SB_N )); do
    if [[ "${SB_PATHS[$i]}" == "$p" ]]; then echo "${SB_TOKS[$i]}"; return 0; fi
    i=$((i+1))
  done
  echo 0
}

# escreve o scope.json de um grupo (lista newline-delimited) em $2
sb_group_scope() {
  printf '%s' "$1" \
    | jq -R -s '{files: (split("\n") | map(select(length > 0))), excluded: []}' \
    > "$2"
}

# gera pack de tentativa para o grupo e ecoa total_tokens_est do manifest
sb_trial_total() {
  local g="$1" n="$2" res bj
  sb_group_scope "$g" "$TMPD/trial-$n-scope.json" || return 1
  res="$(MSR_TS="$TS" bash "$SCRIPT_DIR/msr-pack.sh" \
          --repo "$REPO_ABS" --scope "$TMPD/trial-$n-scope.json" \
          --mode "$MODE" --out "$TMPD/trials" --base "$BASE" --suffix "-t$n")" || return 1
  bj="$(printf '%s' "$res" | jq -r '.pack_json')"
  [[ -n "$bj" && -f "$bj" ]] || return 1
  jq -r '.total_tokens_est' "$bj"
}

# bissecta o grupo $1 em SPLIT_A/SPLIT_B (LPT: maior token no lado mais leve)
sb_split2() {
  local g="$1" order t p sum_a=0 sum_b=0
  SPLIT_A=""
  SPLIT_B=""
  order="$(while IFS= read -r p; do
    [[ -n "$p" ]] || continue
    printf '%s\t%s\n' "$(sb_tok_of "$p")" "$p"
  done <<<"$g" | sort -rn -k1,1)"
  while IFS=$'\t' read -r t p; do
    [[ -n "$p" ]] || continue
    if (( sum_a <= sum_b )); then
      SPLIT_A+="$p"$'\n'; sum_a=$((sum_a + t))
    else
      SPLIT_B+="$p"$'\n'; sum_b=$((sum_b + t))
    fi
  done <<<"$order"
  # garante dois lados nao-vazios (grupos com tokens 0 cairiam todos em A)
  if [[ -z "$SPLIT_B" ]]; then
    SPLIT_B="$(printf '%s' "$SPLIT_A" | tail -1)"$'\n'
    SPLIT_A="$(printf '%s' "$SPLIT_A" | sed '$d')"$'\n'
  fi
}

run_split_batches() {
  local f bytes i t b placed idx bj res cnt total packs_nl=""
  SB_N=0
  SB_PATHS=()
  SB_TOKS=()
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    bytes=0
    if ! is_sensitive "$f" && [[ -f "$REPO_ABS/$f" && -r "$REPO_ABS/$f" ]]; then
      bytes="$(wc -c < "$REPO_ABS/$f" | tr -d '[:space:]')"
    fi
    SB_PATHS[$SB_N]="$f"
    SB_TOKS[$SB_N]="$(tok "$bytes")"
    SB_N=$((SB_N+1))
  done <<<"$SCOPE_FILES"

  (( SB_N > 0 )) || { err "escopo vazio: nada a particionar em lotes."; exit 1; }
  mkdir -p "$TMPD/trials"

  # 1. particao inicial: first-fit decreasing por tokens_est
  local order
  order="$(i=0; while (( i < SB_N )); do printf '%s\t%s\n' "${SB_TOKS[$i]}" "$i"; i=$((i+1)); done | sort -rn -k1,1)"
  local nb=0
  local bin_sum=() bin_files=()
  while IFS=$'\t' read -r t idx; do
    [[ -n "$idx" ]] || continue
    placed=-1
    b=0
    while (( b < nb )); do
      if (( bin_sum[b] + t <= BATCH_SIZE )); then placed=$b; break; fi
      b=$((b+1))
    done
    if (( placed < 0 )); then
      placed=$nb
      bin_sum[$placed]=0
      bin_files[$placed]=""
      nb=$((nb+1))
    fi
    bin_sum[$placed]=$(( bin_sum[placed] + t ))
    bin_files[$placed]+="${SB_PATHS[$idx]}"$'\n'
  done <<<"$order"

  # 2. refinamento por medicao real (pack de tentativa) + bissecao
  local queue=() final=()
  local qhead=0 qtail=0 fc=0 trialn=0
  b=0
  while (( b < nb )); do
    queue[$qtail]="${bin_files[$b]}"
    qtail=$((qtail+1))
    b=$((b+1))
  done
  while (( qhead < qtail )); do
    local g="${queue[$qhead]}"
    qhead=$((qhead+1))
    cnt="$(printf '%s' "$g" | grep -c . | tr -d '[:space:]')"
    (( cnt > 0 )) || continue
    if (( cnt == 1 )); then
      final[$fc]="$g"; fc=$((fc+1)); continue
    fi
    trialn=$((trialn+1))
    total="$(sb_trial_total "$g" "$trialn")" \
      || { err "falha ao medir o lote candidato (tentativa $trialn)."; exit 1; }
    if (( total <= BATCH_SIZE )); then
      final[$fc]="$g"; fc=$((fc+1))
    else
      sb_split2 "$g"
      queue[$qtail]="$SPLIT_A"; qtail=$((qtail+1))
      queue[$qtail]="$SPLIT_B"; qtail=$((qtail+1))
    fi
  done

  # 3. geracao final dos K lotes (pack-<ts>-bN.*) + anotacao batch/oversize
  i=1
  while (( i <= fc )); do
    sb_group_scope "${final[$((i-1))]}" "$TMPD/batch-$i-scope.json" \
      || { err "nao foi possivel preparar o escopo do lote $i."; exit 1; }
    res="$(MSR_TS="$TS" bash "$SCRIPT_DIR/msr-pack.sh" \
            --repo "$REPO_ABS" --scope "$TMPD/batch-$i-scope.json" \
            --mode "$MODE" --out "$OUT_ABS" --base "$BASE" --suffix "-b$i")" \
      || { err "falha ao gerar o lote $i de $fc."; exit 1; }
    bj="$(printf '%s' "$res" | jq -r '.pack_json')"
    [[ -n "$bj" && -f "$bj" ]] || { err "manifest do lote $i nao encontrado."; exit 1; }
    jq --argjson i "$i" --argjson k "$fc" --argjson bs "$BATCH_SIZE" \
       '. + {batch: {index: $i, total: $k}}
          + (if .total_tokens_est > $bs then {oversize: true} else {} end)' \
       "$bj" > "$bj.tmp" && mv "$bj.tmp" "$bj" \
      || { err "nao foi possivel anotar batch/oversize no manifest do lote $i."; exit 1; }
    packs_nl+="$res"$'\n'
    i=$((i+1))
  done

  printf '%s' "$packs_nl" | jq -s '{packs: .}'
}

main() {
  parse_args "$@"
  preflight

  REPO_ABS="$(cd "$REPO" && pwd)"
  OUT_ABS="$(cd "$OUT" && pwd)"
  TS="${MSR_TS:-$(date +%s)}"
  [[ "$TS" =~ ^[0-9]+$ ]] || { err "MSR_TS invalido (esperado epoch numerico): $TS"; exit 1; }

  TMPD="$(mktemp -d)" || { err "nao foi possivel criar directorio temporario."; exit 1; }
  trap 'rm -rf "$TMPD"' EXIT

  SCOPE_FILES="$(jq -r '.files[]' "$SCOPE" 2>/dev/null)"
  FILE_COUNT="$(printf '%s\n' "$SCOPE_FILES" | grep -c . | tr -d '[:space:]')"

  DROP_NL=""
  if [[ "$DEGRADE" == "drop-files" ]]; then
    DROP_NL="$(printf '%s\n' "$DROP" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^$')"$'\n'
    local d
    while IFS= read -r d; do
      [[ -n "$d" ]] || continue
      in_list "$d" "$SCOPE_FILES"$'\n' || err "aviso: --drop contem arquivo fora do escopo (ignorado): $d"
    done <<<"$DROP_NL"
  fi

  if [[ "$DEGRADE" == "split-batches" ]]; then
    run_split_batches
    return
  fi

  resolve_diff_range
  classify_files
  load_tsconfig_paths
  build_diff_section
  build_files_section
  build_deps_section
  build_tests_section
  build_config_section
  build_di_section
  build_nonexpanded_section

  # Metricas por secao (bytes do markdown renderizado)
  local_b() { wc -c < "$1" | tr -d '[:space:]'; }
  B_DIFF="$(local_b "$TMPD/sec_diff.md")";     T_DIFF="$(tok "$B_DIFF")"
  B_FILES="$(local_b "$TMPD/sec_files.md")";   T_FILES="$(tok "$B_FILES")"
  B_DEPS="$(local_b "$TMPD/sec_deps.md")";     T_DEPS="$(tok "$B_DEPS")"
  B_TESTS="$(local_b "$TMPD/sec_tests.md")";   T_TESTS="$(tok "$B_TESTS")"
  B_CONFIG="$(local_b "$TMPD/sec_config.md")"; T_CONFIG="$(tok "$B_CONFIG")"
  B_DI="$(local_b "$TMPD/sec_di.md")";         T_DI="$(tok "$B_DI")"
  TOTAL_TOKENS=$(( T_DIFF + T_FILES + T_DEPS + T_TESTS + T_CONFIG + T_DI ))

  BASE_EFF="${DIFF_BASE_REF:--}"

  # Secao 1: Manifest (montada ao final, com tokens por secao)
  {
    echo "## Manifest"
    echo
    echo "| Campo | Valor |"
    echo "| --- | --- |"
    echo "| Modo | $MODE |"
    echo "| Repo | $REPO_ABS |"
    echo "| Base | $BASE_EFF |"
    echo "| Arquivos no escopo | $FILE_COUNT |"
    echo "| Dependencias 1-hop (arquivos) | $DEPS_COUNT |"
    echo "| Nao expandido (imports) | $NOTEXP_COUNT |"
    echo "| Tokens estimados — Diff | $T_DIFF |"
    echo "| Tokens estimados — Arquivos do escopo | $T_FILES |"
    echo "| Tokens estimados — Dependencias 1-hop | $T_DEPS |"
    echo "| Tokens estimados — Testes associados | $T_TESTS |"
    echo "| Tokens estimados — Configuracao | $T_CONFIG |"
    echo "| Tokens estimados — Mapa de DI | $T_DI |"
    echo "| Total estimado | $TOTAL_TOKENS |"
    echo "| Limite default | $LIMIT_DEFAULT |"
    echo
    if [[ -n "$DIFFONLY_NL$SENSITIVE_NL$DROPPED_NL" ]]; then
      echo "Flags por arquivo:"
      echo
      while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        echo "- \`$f\` — diff_only: true"
      done <<<"$DIFFONLY_NL"
      while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        echo "- \`$f\` — excluded: sensitive"
      done <<<"$SENSITIVE_NL"
      while IFS= read -r f; do
        [[ -n "$f" ]] || continue
        echo "- \`$f\` — dropped: true (degrade drop-files)"
      done <<<"$DROPPED_NL"
      echo
    fi
  } > "$TMPD/sec_manifest.md"

  PACK_MD="$OUT_ABS/pack-$TS$SUFFIX.md"
  PACK_JSON="$OUT_ABS/pack-$TS$SUFFIX.json"

  cat "$TMPD/sec_manifest.md" \
      "$TMPD/sec_diff.md" \
      "$TMPD/sec_files.md" \
      "$TMPD/sec_deps.md" \
      "$TMPD/sec_tests.md" \
      "$TMPD/sec_config.md" \
      "$TMPD/sec_di.md" \
      "$TMPD/sec_nonexp.md" > "$PACK_MD" \
    || { err "nao foi possivel escrever o pack: $PACK_MD"; exit 1; }

  jq -n \
    --argjson ts "$TS" \
    --arg mode "$MODE" \
    --arg repo "$REPO_ABS" \
    --arg base "$BASE_EFF" \
    --arg degrade "$DEGRADE" \
    --arg files "$FILE_META_NL" \
    --argjson b_diff "$B_DIFF"     --argjson t_diff "$T_DIFF" \
    --argjson b_files "$B_FILES"   --argjson t_files "$T_FILES" \
    --argjson b_deps "$B_DEPS"     --argjson t_deps "$T_DEPS" \
    --argjson b_tests "$B_TESTS"   --argjson t_tests "$T_TESTS" \
    --argjson b_config "$B_CONFIG" --argjson t_config "$T_CONFIG" \
    --argjson b_di "$B_DI"         --argjson t_di "$T_DI" \
    --argjson total "$TOTAL_TOKENS" \
    --argjson limit "$LIMIT_DEFAULT" \
    --argjson deps_files "$DEPS_COUNT" \
    --argjson not_expanded "$NOTEXP_COUNT" \
    '{
      timestamp: $ts,
      mode: $mode,
      repo: $repo,
      base: $base,
      files: ($files | split("\n") | map(select(length > 0))
              | map(split("\t") | ({
                  path: .[0],
                  lines: (.[1] | tonumber),
                  bytes: (.[2] | tonumber),
                  tokens_est: (.[3] | tonumber),
                  diff_only: (.[4] == "1"),
                  excluded_sensitive: (.[5] == "1")
                } + (if $degrade != "" then {dropped: (.[6] == "1")} else {} end)))),
      sections: {
        diff:   {bytes: $b_diff,   tokens_est: $t_diff},
        files:  {bytes: $b_files,  tokens_est: $t_files},
        deps:   {bytes: $b_deps,   tokens_est: $t_deps},
        tests:  {bytes: $b_tests,  tokens_est: $t_tests},
        config: {bytes: $b_config, tokens_est: $t_config},
        di_map: {bytes: $b_di,     tokens_est: $t_di}
      },
      deps_files: $deps_files,
      not_expanded: $not_expanded,
      total_tokens_est: $total,
      limit_default: $limit
    } + (if $degrade != "" then {degrade: $degrade} else {} end)' > "$PACK_JSON" \
    || { err "nao foi possivel escrever o manifest: $PACK_JSON"; exit 1; }

  ensure_gitignore

  jq -n --arg md "$PACK_MD" --arg json "$PACK_JSON" '{pack_md: $md, pack_json: $json}'
}

main "$@"
