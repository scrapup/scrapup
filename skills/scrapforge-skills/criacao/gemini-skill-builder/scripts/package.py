#!/usr/bin/env python3
"""Empacota uma skill para upload no Gemini Enterprise.

Uso:   python3 package.py <diretorio-da-skill> [--out <diretorio-saida>] [--force]
Gera <out>/<pasta>.zip com uma única pasta de topo igual ao nome do diretório
(que validate.py exige ser igual ao 'name' do frontmatter).
Só empacota se validate.py não reportar errors; revalida o ZIP gerado.
Exit: 0 = ok; 1 = errors de validação; 2 = uso inválido; 3 = destino já existe.
"""
import argparse
import json
import os
import sys
import zipfile

from validate import Report, collect_dir, validate


def main(argv=None):
    parser = argparse.ArgumentParser(description="Empacota skill para o Gemini Enterprise")
    parser.add_argument("skill_dir")
    parser.add_argument("--out", default=".")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args(argv)

    if not os.path.isdir(args.skill_dir):
        print(f"diretório inexistente: {args.skill_dir}", file=sys.stderr)
        return 2

    pre = validate(args.skill_dir)
    if not pre.ok:
        print(json.dumps(pre.to_dict(), ensure_ascii=False, indent=2))
        return 1

    folder = os.path.basename(os.path.abspath(args.skill_dir))
    os.makedirs(args.out, exist_ok=True)
    zip_path = os.path.join(args.out, folder + ".zip")
    if os.path.exists(zip_path) and not args.force:
        print(f"destino já existe: {zip_path} (use --force para sobrescrever)", file=sys.stderr)
        return 3

    entries, _ = collect_dir(args.skill_dir, Report(args.skill_dir))
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as zf:
        for entry in sorted(entries, key=lambda e: e.path):
            source = os.path.join(args.skill_dir, *entry.path.split("/"))
            zf.write(source, f"{folder}/{entry.path}")

    post = validate(zip_path)
    if not post.ok:
        os.remove(zip_path)
    print(json.dumps({"zip": zip_path if post.ok else None, "ok": post.ok,
                      "errors": post.errors, "warnings": post.warnings},
                     ensure_ascii=False, indent=2))
    return 0 if post.ok else 1


if __name__ == "__main__":
    sys.exit(main())
