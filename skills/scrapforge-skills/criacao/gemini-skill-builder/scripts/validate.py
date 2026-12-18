#!/usr/bin/env python3
"""Valida uma skill para o Gemini Enterprise (diretório ou arquivo .zip).

Uso:   python3 validate.py <diretorio|arquivo.zip>
Saída: JSON em stdout: {"target", "ok", "errors": [...], "warnings": [...]}
       cada item: {"rule", "path", "message"}
Exit:  0 = sem errors; 1 = com errors; 2 = uso inválido.
Fonte das regras: references/gemini-spec.md e references/script-policy.md
"""
import json
import os
import re
import stat
import sys
import zipfile
from dataclasses import dataclass

MAX_NAME = 64
MAX_DESCRIPTION = 1024
MAX_LICENSE = 1024
MAX_BODY_CHARS = 500_000
MAX_FILES = 100
MAX_DEPTH = 10
MAX_BYTES = 100 * 1024 * 1024
# Arquivos de código fazem o Gemini Chat recusar a skill inteira (sonda 2026-11-16,
# references/script-policy.md). Lista conservadora: só .py foi observado.
CODE_EXTS = (
    ".py", ".pyw", ".pyc", ".sh", ".bash", ".zsh", ".ksh", ".fish",
    ".js", ".mjs", ".cjs", ".ts", ".tsx", ".jsx", ".rb", ".pl", ".php", ".lua",
    ".go", ".rs", ".java", ".jar", ".class", ".kt", ".scala", ".swift",
    ".c", ".h", ".cc", ".cpp", ".hpp", ".cs", ".r",
    ".ps1", ".psm1", ".bat", ".cmd", ".vbs",
    ".exe", ".dll", ".so", ".dylib", ".bin", ".app", ".msi", ".wasm",
)

NAME_RE = re.compile(r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
KNOWN_KEYS = {"name", "description", "license", "metadata"}
CLAUDE_KEYS = {
    "allowed-tools", "user-invocable", "paths", "model", "effort",
    "disable-model-invocation", "argument-hint",
}
EXCLUDED_DIRS = {"__pycache__", ".git"}
EXCLUDED_FILES = {".DS_Store"}



class FrontmatterError(ValueError):
    pass


@dataclass
class Entry:
    path: str  # relativo à raiz da skill, separador "/"
    size: int
    symlink: bool = False


class Report:
    def __init__(self, target):
        self.target = target
        self.errors = []
        self.warnings = []

    @property
    def ok(self):
        return not self.errors

    def error(self, rule, path, message):
        self.errors.append({"rule": rule, "path": path, "message": message})

    def warn(self, rule, path, message):
        self.warnings.append({"rule": rule, "path": path, "message": message})

    def to_dict(self):
        return {"target": self.target, "ok": self.ok,
                "errors": self.errors, "warnings": self.warnings}


def excluded(path):
    parts = path.split("/")
    name = parts[-1]
    return (name in EXCLUDED_FILES or name.endswith(".pyc")
            or any(p in EXCLUDED_DIRS for p in parts[:-1]))


# --------------------------------------------------------------------------
# Frontmatter (subconjunto de YAML: escalares em linha única, listas e
# um nível de mapa aninhado — suficiente para name/description/license/metadata)
# --------------------------------------------------------------------------

def _scalar(raw):
    raw = raw.strip()
    if raw in ("|", ">", "|-", ">-", "|+", ">+"):
        raise FrontmatterError("block scalar (| ou >) não suportado; use valor em linha única")
    if len(raw) >= 2 and raw[0] == raw[-1] and raw[0] in "\"'":
        inner = raw[1:-1]
        if raw[0] == '"':
            return inner.replace('\\"', '"').replace("\\\\", "\\")
        return inner.replace("''", "'")
    if raw.startswith("[") and raw.endswith("]"):
        body = raw[1:-1].strip()
        return [_scalar(p) for p in body.split(",")] if body else []
    return raw


def parse_frontmatter(text):
    text = text.replace("\r\n", "\n")
    lines = text.split("\n")
    if not lines or lines[0].rstrip() != "---":
        raise FrontmatterError("SKILL.md deve começar com '---' na primeira linha")
    close = next((i for i in range(1, len(lines)) if lines[i].rstrip() == "---"), None)
    if close is None:
        raise FrontmatterError("frontmatter sem '---' de fechamento")

    data = {}
    top_key = None      # chave de topo cujo valor é mapa/lista aninhado
    nested_key = None   # chave do mapa aninhado cujo valor é lista
    child_indent = None
    for ln in lines[1:close]:
        stripped = ln.strip()
        if not stripped or stripped.startswith("#"):
            continue
        indent = len(ln) - len(ln.lstrip(" "))
        if indent == 0:
            if ":" not in stripped:
                raise FrontmatterError(f"linha inválida: {stripped!r}")
            key, value = stripped.split(":", 1)
            key = key.strip()
            if key in data:
                raise FrontmatterError(f"chave duplicada: {key}")
            if value.strip() == "":
                data[key] = {}
                top_key, nested_key, child_indent = key, None, None
            else:
                data[key] = _scalar(value)
                top_key, nested_key, child_indent = None, None, None
            continue
        if top_key is None:
            raise FrontmatterError(f"indentação inesperada: {stripped!r}")
        parent = data[top_key]
        if stripped.startswith("- ") or stripped == "-":
            item = _scalar(stripped[1:])
            if nested_key is not None:
                parent[nested_key].append(item)
            elif isinstance(parent, list) or parent == {}:
                if parent == {}:
                    parent = data[top_key] = []
                parent.append(item)
            else:
                raise FrontmatterError(f"lista em posição inválida: {stripped!r}")
            continue
        if child_indent is None:
            child_indent = indent
        if not isinstance(parent, dict) or indent != child_indent or ":" not in stripped:
            raise FrontmatterError(
                f"estrutura não suportada (aninhamento > 2 níveis ou linha inválida): {stripped!r}")
        key, value = stripped.split(":", 1)
        key = key.strip()
        if value.strip() == "":
            parent[key] = []
            nested_key = key
        else:
            parent[key] = _scalar(value)
            nested_key = None
    body = "\n".join(lines[close + 1:])
    return data, body


# --------------------------------------------------------------------------
# Coleta de arquivos
# --------------------------------------------------------------------------

def collect_dir(root, report):
    entries = []
    for dirpath, dirnames, filenames in os.walk(root, followlinks=False):
        rel_dir = os.path.relpath(dirpath, root).replace(os.sep, "/")
        rel_dir = "" if rel_dir == "." else rel_dir + "/"
        for d in list(dirnames):
            if os.path.islink(os.path.join(dirpath, d)):
                report.error("E-SYMLINK", rel_dir + d, "symlink não é permitido no pacote")
                dirnames.remove(d)
        dirnames[:] = [d for d in dirnames if d not in EXCLUDED_DIRS]
        for f in filenames:
            rel = rel_dir + f
            if excluded(rel):
                continue
            full = os.path.join(dirpath, f)
            is_link = os.path.islink(full)
            entries.append(Entry(rel, 0 if is_link else os.path.getsize(full), is_link))

    def read(rel):
        with open(os.path.join(root, *rel.split("/")), "rb") as fh:
            return fh.read()

    return entries, read


def collect_zip(path, report):
    if os.path.getsize(path) > MAX_BYTES:
        report.error("E-ZIP-SIZE", path, "ZIP compactado excede 100 MB")
    zf = zipfile.ZipFile(path)
    raw, seen = [], set()
    for info in zf.infolist():
        name = info.filename
        if name.endswith("/"):
            continue
        if name.startswith("/") or ".." in name.split("/"):
            report.error("E-PATH", name, "caminho absoluto ou com '..' não é permitido")
            continue
        if name in seen:
            report.error("E-DUPLICATE", name, "caminho duplicado no ZIP")
            continue
        seen.add(name)
        is_link = stat.S_ISLNK(info.external_attr >> 16)
        raw.append((name, info.file_size, is_link))

    tops = {n.split("/")[0] for n, _, _ in raw if "/" in n}
    root_files = [n for n, _, _ in raw if "/" not in n]
    prefix, folder = "", None
    if not root_files and len(tops) == 1:
        folder = next(iter(tops))
        prefix = folder + "/"
    entries = [Entry(n[len(prefix):], s, link) for n, s, link in raw if not excluded(n)]
    return entries, (lambda rel: zf.read(prefix + rel)), folder


# --------------------------------------------------------------------------
# Regras
# --------------------------------------------------------------------------

def check_skill_md(text, folder, report):
    try:
        fm, body = parse_frontmatter(text)
    except FrontmatterError as exc:
        report.error("E-FRONTMATTER", "SKILL.md", str(exc))
        return

    name = fm.get("name")
    if not isinstance(name, str) or not name:
        report.error("E-NAME-MISSING", "SKILL.md", "campo 'name' obrigatório")
    else:
        if len(name) > MAX_NAME or not NAME_RE.match(name):
            report.error("E-NAME-FORMAT", "SKILL.md",
                         "'name' deve ter 1-64 chars, só a-z, 0-9 e '-', sem '-' nas pontas nem '--'")
        if folder is not None and name != folder:
            report.error("E-NAME-FOLDER", "SKILL.md",
                         f"'name' ({name}) difere da pasta pai ({folder})")

    desc = fm.get("description")
    if not isinstance(desc, str) or not desc.strip():
        report.error("E-DESCRIPTION-MISSING", "SKILL.md", "campo 'description' obrigatório")
    elif len(desc) > MAX_DESCRIPTION:
        report.error("E-DESCRIPTION-LENGTH", "SKILL.md",
                     f"'description' tem {len(desc)} chars (máx. {MAX_DESCRIPTION})")

    if "license" in fm:
        lic = fm["license"]
        if not isinstance(lic, str) or not lic.strip():
            report.error("E-LICENSE-EMPTY", "SKILL.md", "'license' presente mas vazio")
        elif len(lic) > MAX_LICENSE:
            report.error("E-LICENSE-LENGTH", "SKILL.md", f"'license' excede {MAX_LICENSE} chars")

    if "metadata" in fm:
        md = fm["metadata"]
        if not isinstance(md, dict):
            report.error("E-METADATA-TYPE", "SKILL.md", "'metadata' deve ser mapa chave-valor")
        else:
            for key, value in md.items():
                valid = isinstance(value, str) or (
                    isinstance(value, list) and all(isinstance(i, str) for i in value))
                if not valid:
                    report.error("E-METADATA-VALUE", "SKILL.md",
                                 f"metadata.{key} deve ser string ou lista de strings")

    for key in fm:
        if key in CLAUDE_KEYS:
            report.warn("W-CLAUDE-KEY", "SKILL.md",
                        f"chave '{key}' é específica do Claude Code; remover (ver references/conversao-claude.md)")
        elif key not in KNOWN_KEYS:
            report.warn("W-UNKNOWN-KEY", "SKILL.md", f"chave '{key}' não documentada pelo Gemini Enterprise")

    if len(body) > MAX_BODY_CHARS:
        report.error("E-BODY-LENGTH", "SKILL.md",
                     f"corpo tem {len(body)} chars (máx. {MAX_BODY_CHARS}); mover conteúdo para references/")
    if "/scrapforge:" in body:
        report.warn("W-CLAUDE-REF", "SKILL.md", "referência '/scrapforge:' não existe no Gemini")


def validate_entries(entries, read, folder, report):
    if len(entries) > MAX_FILES:
        report.error("E-FILE-COUNT", "", f"{len(entries)} arquivos (máx. {MAX_FILES})")
    total = sum(e.size for e in entries)
    if total > MAX_BYTES:
        report.error("E-TOTAL-SIZE", "", "tamanho descompactado excede 100 MB")

    for e in entries:
        parts = e.path.split("/")
        if e.symlink:
            report.error("E-SYMLINK", e.path, "symlink não é permitido no pacote")
        if e.path.startswith("/") or ".." in parts:
            report.error("E-PATH", e.path, "caminho absoluto ou com '..' não é permitido")
        if len(parts) - 1 > MAX_DEPTH:
            report.error("E-DEPTH", e.path, f"profundidade {len(parts) - 1} (máx. {MAX_DEPTH})")
        if e.path.lower().endswith(CODE_EXTS):
            report.error("E-CODE-FILE", e.path,
                         "arquivo de código: o Gemini Chat recusa a skill; entregue o script ao "
                         "utilizador como bloco de código num .md em references/ (ver references/script-policy.md)")

    skill_mds = [e for e in entries if e.path.split("/")[-1] == "SKILL.md"]
    if len(skill_mds) != 1:
        report.error("E-SKILLMD-COUNT", "", f"{len(skill_mds)} arquivos SKILL.md (exigido: exatamente 1)")
    if not any(e.path == "SKILL.md" for e in entries):
        report.error("E-SKILLMD-LOCATION", "", "SKILL.md deve estar na raiz da skill")
        return

    try:
        text = read("SKILL.md").decode("utf-8")
    except UnicodeDecodeError:
        report.error("E-ENCODING", "SKILL.md", "SKILL.md deve estar em UTF-8")
        return
    check_skill_md(text, folder, report)

    for e in entries:
        if e.symlink or e.path == "SKILL.md" or e.path.lower().endswith(CODE_EXTS):
            continue
        if read(e.path)[:2] == b"#!":
            report.warn("W-SHEBANG", e.path,
                        "arquivo começa com shebang; o Gemini pode tratá-lo como executável")


def validate(target):
    report = Report(target)
    if os.path.isdir(target):
        entries, read = collect_dir(target, report)
        folder = os.path.basename(os.path.abspath(target))
    elif os.path.isfile(target) and zipfile.is_zipfile(target):
        entries, read, folder = collect_zip(target, report)
    else:
        report.error("E-TARGET", target, "alvo deve ser diretório ou arquivo .zip")
        return report
    validate_entries(entries, read, folder, report)
    return report


def main(argv):
    if len(argv) != 2:
        print(__doc__, file=sys.stderr)
        return 2
    report = validate(argv[1])
    print(json.dumps(report.to_dict(), ensure_ascii=False, indent=2))
    return 0 if report.ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
