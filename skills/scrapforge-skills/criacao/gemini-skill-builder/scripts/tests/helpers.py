import os
import sys

SCRIPTS_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if SCRIPTS_DIR not in sys.path:
    sys.path.insert(0, SCRIPTS_DIR)

VALID_DESCRIPTION = "Revisa textos para clientes. Use quando pedirem revisão ou edição de texto."


def skill_md(name="demo-skill", description=VALID_DESCRIPTION, extra="", body="\n# Corpo\n"):
    return f"---\nname: {name}\ndescription: {description}\n{extra}---\n{body}"


def make_skill(base, folder="demo-skill", md=None, files=None):
    root = os.path.join(base, folder)
    os.makedirs(root)
    with open(os.path.join(root, "SKILL.md"), "w", encoding="utf-8") as fh:
        fh.write(md if md is not None else skill_md(name=folder))
    for rel, content in (files or {}).items():
        full = os.path.join(root, *rel.split("/"))
        os.makedirs(os.path.dirname(full), exist_ok=True)
        with open(full, "w", encoding="utf-8") as fh:
            fh.write(content)
    return root


def error_rules(report):
    return {e["rule"] for e in report.errors}


def warning_rules(report):
    return {w["rule"] for w in report.warnings}
