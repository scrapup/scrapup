#!/usr/bin/env bash
# msr-di-map.sh — mapeia tokens de injecao de dependencia NestJS usados no escopo
# e localiza os seus registos (providers) no repositorio.
# Saida (stdout): {"tokens": [...], "consumers": [...]}
# Heuristica por rg/awk — sem parser AST. Casos nao cobertos caem em
# DINAMICO/NAO_ENCONTRADO (falha aberta e visivel).
set -u -o pipefail

REPO=""
SCOPE=""

TSCONFIG_BASEURL="."
TSCONFIG_PATHS=""

err() { echo "msr-di-map: $*" >&2; }

usage() {
  cat <<'EOF'
Usage: msr-di-map.sh --repo <path> --scope <scope.json> --json
  --repo <path>    raiz do repositorio analisado
  --scope <json>   ficheiro JSON {"files": [...]} com paths relativos ao repo
  --json           saida JSON (sempre activa; flag aceite por contrato)
Exit codes: 0 ok | 1 erro de input | 2 dependencia ausente
EOF
}

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --repo) REPO="${2:-}"; shift 2 ;;
      --scope) SCOPE="${2:-}"; shift 2 ;;
      --json) shift ;;
      -h|--help) usage; exit 0 ;;
      *) err "flag desconhecida: $1"; usage; exit 1 ;;
    esac
  done
}

preflight() {
  command -v jq >/dev/null 2>&1 || { err "jq ausente no PATH. Instale com: brew install jq (macOS) ou apt-get install jq (Linux)."; exit 2; }
  command -v rg >/dev/null 2>&1 || { err "rg ausente no PATH. Instale com: brew install ripgrep (macOS) ou apt-get install ripgrep (Linux)."; exit 2; }

  [[ -n "$REPO" ]] || { err "--repo obrigatorio."; usage; exit 1; }
  [[ -d "$REPO" ]] || { err "--repo nao e um directorio: $REPO"; exit 1; }
  [[ -n "$SCOPE" ]] || { err "--scope obrigatorio."; usage; exit 1; }
  [[ -f "$SCOPE" ]] || { err "--scope nao e um ficheiro: $SCOPE"; exit 1; }
  jq -e '.files | type == "array"' "$SCOPE" >/dev/null 2>&1 \
    || { err "scope invalido: esperado JSON com {\"files\": [...]}."; exit 1; }
}

# rg dentro do repo (paths relativos na saida), ignorando artefactos gerados e testes.
# Path explicito (./) e obrigatorio: sem ele, rg le o stdin herdado quando chamado
# dentro de loops while-read, consumindo as linhas do loop e pesquisando o texto errado.
# --no-ignore: exclusoes sao explicitas via -g; gitignore de directorios acima do
#   --repo nao pode ocultar ficheiros do repo analisado.
# --sort path torna o head -1 dos chamadores deterministico.
# Globs negativos ficam DEPOIS de "$@": no rg, o ultimo glob que casa vence, e um
#   -g '*.ts' do chamador re-incluiria os specs se viesse por ultimo.
rg_repo() {
  (cd "$REPO" && rg --no-messages --no-ignore --sort path "$@" \
    -g '!node_modules' -g '!dist' -g '!build' -g '!coverage' \
    -g '!*.spec.ts' -g '!*.test.ts' \
    ./ | sed 's@^\./@@')
}

# Carrega baseUrl e paths do tsconfig.json (aliases de import).
load_tsconfig() {
  local ts="$REPO/tsconfig.json" json
  [[ -f "$ts" ]] || return 0
  json="$(sed 's@^[[:space:]]*//.*@@' "$ts")"
  TSCONFIG_BASEURL="$(printf '%s' "$json" | jq -r '.compilerOptions.baseUrl // "."' 2>/dev/null)" || TSCONFIG_BASEURL="."
  TSCONFIG_PATHS="$(printf '%s' "$json" | jq -r '(.compilerOptions.paths // {}) | to_entries[] | [.key, .value[0]] | @tsv' 2>/dev/null)" || TSCONFIG_PATHS=""
}

# Normaliza um path removendo segmentos . e .. (sem tocar no filesystem).
normalize_path() {
  printf '%s' "$1" | awk -F'/' '{
    n = 0
    for (i = 1; i <= NF; i++) {
      if ($i == "" || $i == ".") continue
      if ($i == "..") { if (n > 0) n--; continue }
      parts[++n] = $i
    }
    out = ""
    for (i = 1; i <= n; i++) out = out (i > 1 ? "/" : "") parts[i]
    print out
  }'
}

# Devolve o specifier do import que traz <ident> para <file> (vazio se nao houver).
find_import_spec() {
  local file="$1" ident="$2"
  rg -n -e "import[^;]*\b${ident}\b[^;]*from" "$REPO/$file" 2>/dev/null \
    | head -1 \
    | sed -nE "s/.*from[[:space:]]*['\"]([^'\"]+)['\"].*/\1/p"
}

# Resolve um specifier de import para path relativo ao repo.
# Saida: path existente | "EXTERNAL" (pacote externo) | vazio (nao resolvido).
resolve_import() {
  local spec="$1" from="$2" cand="" alias target ap tp p
  if [[ "$spec" == .* ]]; then
    cand="$(normalize_path "$(dirname "$from")/$spec")"
  else
    while IFS=$'\t' read -r alias target; do
      [[ -n "$alias" ]] || continue
      if [[ "$alias" == *\* ]]; then
        ap="${alias%\*}"; tp="${target%\*}"
        if [[ "$spec" == "$ap"* ]]; then
          cand="$(normalize_path "$TSCONFIG_BASEURL/$tp${spec#"$ap"}")"
          break
        fi
      elif [[ "$spec" == "$alias" ]]; then
        cand="$(normalize_path "$TSCONFIG_BASEURL/$target")"
        break
      fi
    done <<<"$TSCONFIG_PATHS"
    [[ -n "$cand" ]] || { echo "EXTERNAL"; return; }
  fi
  for p in "$cand" "$cand.ts" "$cand.tsx" "$cand/index.ts"; do
    [[ -f "$REPO/$p" ]] && { echo "$p"; return; }
  done
  echo ""
}

# Extrai a implementacao na vizinhanca de um provide: (useClass/useFactory/useValue/useExisting).
extract_implementation() {
  local file="$1" lineno="$2"
  awk -v start="$lineno" 'NR >= start && NR < start + 10' "$REPO/$file" | awk '
    match($0, /useClass[ \t]*:[ \t]*[A-Za-z_$][A-Za-z0-9_$]*/) {
      s = substr($0, RSTART, RLENGTH); sub(/.*:[ \t]*/, "", s)
      print s " (useClass)"; exit
    }
    match($0, /useExisting[ \t]*:[ \t]*[A-Za-z_$][A-Za-z0-9_$]*/) {
      s = substr($0, RSTART, RLENGTH); sub(/.*:[ \t]*/, "", s)
      print s " (useExisting)"; exit
    }
    /useValue[ \t]*:/ { print "(useValue)"; exit }
    /useFactory/ { fact = 1 }
    fact && match($0, /new[ \t]+[A-Za-z_$][A-Za-z0-9_$]*/) {
      s = substr($0, RSTART, RLENGTH); sub(/new[ \t]+/, "", s)
      print s " (useFactory)"; exit
    }
    fact && match($0, /useFactory[ \t]*:[ \t]*[A-Za-z_$][A-Za-z0-9_$]*[ \t]*[,}]/) {
      s = substr($0, RSTART, RLENGTH); sub(/useFactory[ \t]*:[ \t]*/, "", s); sub(/[ \t]*[,}]$/, "", s)
      print s " (useFactory)"; exit
    }
    END { if (fact) print "(useFactory)" }
  ' | head -1
}

# Programa awk de colecta: emite "kind<TAB>token<TAB>linha" por ocorrencia.
read -r -d '' AWK_COLLECT <<'AWK' || true
function emit(kind, token) { printf "%s\t%s\t%d\n", kind, token, NR }
function firstid(s) {
  if (match(s, /[A-Za-z_$][A-Za-z0-9_$]*/)) return substr(s, RSTART, RLENGTH)
  return ""
}
{
  line = $0

  # --- @Inject(...) : identificador | literal | chamada dinamica ---
  pos = 1
  while ((i = index(substr(line, pos), "@Inject(")) > 0) {
    start = pos + i - 1 + 8
    inner = substr(line, start)
    sub(/^[ \t]*/, "", inner)
    c = substr(inner, 1, 1)
    if (c == "'" || c == "\"") {
      rest = substr(inner, 2)
      j = index(rest, c)
      tok = (j > 0) ? substr(rest, 1, j - 1) : rest
      if (tok != "") emit("inject-literal", tok)
    } else {
      id = firstid(inner)
      if (id != "") {
        after = substr(inner, index(inner, id) + length(id))
        sub(/^[ \t]*/, "", after)
        if (substr(after, 1, 1) == "(") {
          arg = firstid(substr(after, 2))
          if (id == "getRepositoryToken")      emit("repository", arg)
          else if (id == "getModelToken")      emit("model", arg)
          else if (id == "getQueueToken")      emit("queue", arg)
          else {
            rest = substr(after, 2)
            j = index(rest, ")")
            emit("inject-dynamic", (j > 0) ? id "(" substr(rest, 1, j) : id)
          }
        } else {
          emit("inject-identifier", id)
        }
      }
    }
    pos = start
  }

  # --- @InjectRepository(Entity) ---
  if ((i = index(line, "@InjectRepository(")) > 0) {
    arg = firstid(substr(line, i + 18))
    if (arg != "") emit("repository", arg)
  }

  # --- @InjectModel(Nome | Nome.name | 'literal') ---
  if ((i = index(line, "@InjectModel(")) > 0) {
    rest = substr(line, i + 13)
    sub(/^[ \t]*/, "", rest)
    c = substr(rest, 1, 1)
    if (c == "'" || c == "\"") {
      rest2 = substr(rest, 2); j = index(rest2, c)
      tok = (j > 0) ? substr(rest2, 1, j - 1) : ""
    } else tok = firstid(rest)
    if (tok != "") emit("model", tok)
  }

  # --- @InjectQueue('nome') ---
  if ((i = index(line, "@InjectQueue(")) > 0) {
    rest = substr(line, i + 13)
    sub(/^[ \t]*/, "", rest)
    c = substr(rest, 1, 1)
    if (c == "'" || c == "\"") {
      rest2 = substr(rest, 2); j = index(rest2, c)
      tok = (j > 0) ? substr(rest2, 1, j - 1) : ""
      if (tok != "") emit("queue", tok)
    }
  }

  # --- parametros de construtor sem decorator (DI implicita por tipo) ---
  if (line ~ /constructor[ \t]*\(/) { inctor = 1; pending = 0 }
  if (inctor) {
    has_decorator = (line ~ /@Inject\(|@InjectRepository\(|@InjectModel\(|@InjectQueue\(/) ? 1 : 0
    tmp = line
    found_param = 0
    while (match(tmp, /(private|protected|public)[ \t]+(readonly[ \t]+)?[A-Za-z_$][A-Za-z0-9_$]*[ \t]*:[ \t]*[A-Za-z_$][A-Za-z0-9_$]*/)) {
      seg = substr(tmp, RSTART, RLENGTH)
      found_param = 1
      k = split(seg, parts, ":")
      type = parts[k]; gsub(/[ \t]/, "", type)
      if (!has_decorator && !pending && type ~ /^[A-Z]/ && \
          type !~ /^(String|Number|Boolean|Object|Array|Function|Date|Promise|Record|Map|Set|Symbol|BigInt)$/)
        emit("implicit-type", type)
      pending = 0
      tmp = substr(tmp, RSTART + RLENGTH)
    }
    if (has_decorator && !found_param) pending = 1
    if (line ~ /^[ \t]*\)[ \t]*\{/ || line ~ /\)[ \t]*\{/) inctor = 0
  }
}
AWK

# Constroi um registo JSON (compacto) de token. Strings vazias viram null.
emit_token() {
  local kind="$1" token="$2" used="$3" defined="$4" provided="$5" impl="$6" status="$7"
  jq -cn --arg token "$token" --arg kind "$kind" --arg used "$used" \
        --arg def "$defined" --arg prov "$provided" --arg impl "$impl" --arg status "$status" '
    {token: $token, kind: $kind, used_at: $used,
     defined_at: (if $def == "" then null else $def end),
     provided_at: (if $prov == "" then null else $prov end),
     implementation: (if $impl == "" then null else $impl end),
     status: $status}'
}

# Localiza export const <ident> em <file> (relativo); ecoa "file:linha" ou vazio.
find_const_def() {
  local file="$1" ident="$2" ln
  ln="$(rg -n --no-messages -e "export const[[:space:]]+${ident}\b" "$REPO/$file" 2>/dev/null | head -1 | cut -d: -f1)"
  [[ -n "$ln" ]] && echo "$file:$ln" || echo ""
}

# Localiza class <name> em <file> (relativo); ecoa "file:linha" ou vazio.
find_class_def() {
  local file="$1" name="$2" ln
  ln="$(rg -n --no-messages -e "class[[:space:]]+${name}\b" "$REPO/$file" 2>/dev/null | head -1 | cut -d: -f1)"
  [[ -n "$ln" ]] && echo "$file:$ln" || echo ""
}

resolve_token() {
  local kind="$1" tok="$2" used="$3" file="${3%%:*}"
  local defined="" provided="" impl="" status="" spec="" resolved="" external=0 hit=""

  case "$kind" in
    inject-dynamic)
      emit_token "$kind" "$tok" "$used" "" "" "" "DINAMICO"
      return
      ;;

    inject-identifier)
      spec="$(find_import_spec "$file" "$tok")"
      if [[ -n "$spec" ]]; then
        resolved="$(resolve_import "$spec" "$file")"
        if [[ "$resolved" == "EXTERNAL" ]]; then
          external=1; resolved=""
        fi
      fi
      if [[ -n "$resolved" ]]; then
        defined="$(find_const_def "$resolved" "$tok")"
      elif [[ "$external" -eq 0 ]]; then
        defined="$(find_const_def "$file" "$tok")"
        [[ -n "$defined" ]] || defined="$(rg_repo -n -g '*.ts' -e "export const[[:space:]]+${tok}\b" | head -1 | cut -d: -f1,2)"
      fi
      hit="$(rg_repo -n -g '*.ts' -e "provide:[[:space:]]*${tok}\b" | head -1)"
      if [[ -n "$hit" ]]; then
        provided="$(printf '%s' "$hit" | cut -d: -f1,2)"
        impl="$(extract_implementation "$(printf '%s' "$hit" | cut -d: -f1)" "$(printf '%s' "$hit" | cut -d: -f2)")"
      fi
      ;;

    inject-literal)
      hit="$(rg_repo -n -g '*.ts' -e "provide:[[:space:]]*['\"]${tok}['\"]" | head -1)"
      if [[ -n "$hit" ]]; then
        provided="$(printf '%s' "$hit" | cut -d: -f1,2)"
        impl="$(extract_implementation "$(printf '%s' "$hit" | cut -d: -f1)" "$(printf '%s' "$hit" | cut -d: -f2)")"
      fi
      ;;

    repository)
      defined="$(rg_repo -n -g '*.ts' -e "class[[:space:]]+${tok}\b" | head -1 | cut -d: -f1,2)"
      provided="$(rg_repo -nU -g '*.ts' -e "TypeOrmModule\.forFeature\(\[[^\]]*\b${tok}\b" | head -1 | cut -d: -f1,2)"
      [[ -n "$provided" ]] && impl="Repository<${tok}>"
      ;;

    model)
      defined="$(rg_repo -n -g '*.ts' -e "class[[:space:]]+${tok}\b" | head -1 | cut -d: -f1,2)"
      provided="$(rg_repo -nU -g '*.module.ts' -e "\.forFeature(Async)?\(\[[^\]]*\b${tok}\b" | head -1 | cut -d: -f1,2)"
      [[ -n "$provided" ]] && impl="Model<${tok}>"
      ;;

    queue)
      provided="$(rg_repo -nU -g '*.ts' -e "registerQueue[A-Za-z]*\([^)]*['\"]${tok}['\"]" | head -1 | cut -d: -f1,2)"
      [[ -n "$provided" ]] && impl="Queue(${tok})"
      ;;

    implicit-type)
      spec="$(find_import_spec "$file" "$tok")"
      if [[ -n "$spec" ]]; then
        resolved="$(resolve_import "$spec" "$file")"
        if [[ "$resolved" == "EXTERNAL" ]]; then
          external=1; resolved=""
        fi
      fi
      if [[ -n "$resolved" ]]; then
        defined="$(find_class_def "$resolved" "$tok")"
      elif [[ "$external" -eq 0 ]]; then
        defined="$(find_class_def "$file" "$tok")"
        [[ -n "$defined" ]] || defined="$(rg_repo -n -g '*.ts' -e "export[[:space:]]+(abstract[[:space:]]+)?class[[:space:]]+${tok}\b" | head -1 | cut -d: -f1,2)"
      fi
      provided="$(rg_repo -nU -g '*.module.ts' -e "providers:[[:space:]]*\[[^\]]*\b${tok}\b" | head -1 | cut -d: -f1,2)"
      [[ -n "$provided" ]] && impl="$tok"
      ;;
  esac

  if [[ -n "$provided" ]]; then
    status="OK"
  elif [[ "$external" -eq 1 ]]; then
    status="EXTERNO"
  else
    status="NAO_ENCONTRADO"
  fi
  emit_token "$kind" "$tok" "$used" "$defined" "$provided" "$impl" "$status"
}

# Direccao inversa: tokens registados em *.module.ts do escopo -> consumidores no repo.
collect_consumers() {
  local file="$1" line lineno content tok hit
  rg -n --no-messages -e "provide[[:space:]]*:" "$REPO/$file" 2>/dev/null | while IFS= read -r line; do
    lineno="${line%%:*}"
    content="${line#*:}"
    tok="$(printf '%s' "$content" | sed -nE "s/.*provide[[:space:]]*:[[:space:]]*'([^']+)'.*/\1/p")"
    [[ -n "$tok" ]] || tok="$(printf '%s' "$content" | sed -nE 's/.*provide[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p')"
    [[ -n "$tok" ]] || tok="$(printf '%s' "$content" | sed -nE 's/.*provide[[:space:]]*:[[:space:]]*([A-Za-z_$][A-Za-z0-9_$]*).*/\1/p')"
    [[ -n "$tok" ]] || continue
    rg_repo -n -g '*.ts' \
      -e "@Inject\([[:space:]]*${tok}[[:space:]]*\)" \
      -e "@Inject\([[:space:]]*['\"]${tok}['\"][[:space:]]*\)" \
      | while IFS= read -r hit; do
          jq -cn --arg token "$tok" --arg used "$(printf '%s' "$hit" | cut -d: -f1,2)" \
            '{token: $token, used_at: $used}'
        done
  done
}

main() {
  parse_args "$@"
  preflight
  load_tsconfig

  local tokens_jsonl="" consumers_jsonl=""
  local file collected rec kind tok lineno out

  while IFS= read -r file; do
    [[ -n "$file" ]] || continue
    if [[ ! -f "$REPO/$file" ]]; then
      err "aviso: ficheiro do escopo nao existe no repo, ignorado: $file"
      continue
    fi
    case "$file" in
      *.ts|*.tsx) ;;
      *) err "aviso: ficheiro nao TypeScript ignorado: $file"; continue ;;
    esac

    collected="$(awk "$AWK_COLLECT" "$REPO/$file")"
    while IFS=$'\t' read -r kind tok lineno; do
      [[ -n "$kind" && -n "$tok" ]] || continue
      rec="$(resolve_token "$kind" "$tok" "$file:$lineno")"
      tokens_jsonl+="$rec"$'\n'
    done <<<"$collected"

    if [[ "$file" == *.module.ts ]]; then
      out="$(collect_consumers "$file")"
      [[ -n "$out" ]] && consumers_jsonl+="$out"$'\n'
    fi
  done < <(jq -r '.files[]' "$SCOPE")

  jq -n \
    --argjson tokens "$(printf '%s' "$tokens_jsonl" | jq -s '.')" \
    --argjson consumers "$(printf '%s' "$consumers_jsonl" | jq -s '.')" \
    '{tokens: $tokens, consumers: $consumers}'
}

main "$@"
