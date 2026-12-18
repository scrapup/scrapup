#!/usr/bin/env python3
"""Sonda o ambiente de execução de scripts do Gemini Enterprise.

Uso: python3 probe.py <env|network|files|sleep> [segundos]
Saída: JSON em stdout. Nunca imprime valores de variáveis de ambiente, só nomes.
"""
import importlib.util
import json
import os
import platform
import shutil
import subprocess
import sys
import tempfile
import time

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
SKILL_ROOT = os.path.dirname(SCRIPT_DIR)
THIRD_PARTY = ["requests", "httpx", "pandas", "numpy", "yaml", "bs4", "openpyxl", "matplotlib", "google"]
BINARIES = ["bash", "sh", "curl", "wget", "jq", "git", "zip", "unzip", "pip", "pip3", "node"]


def _err(exc):
    return f"ERRO {type(exc).__name__}: {exc}"


def env():
    return {
        "python": sys.version,
        "executable": sys.executable,
        "platform": platform.platform(),
        "cwd": os.getcwd(),
        "script_dir": SCRIPT_DIR,
        "uid": os.getuid() if hasattr(os, "getuid") else None,
        "argv": sys.argv,
        "env_var_names": sorted(os.environ.keys()),
        "third_party_modules": {m: importlib.util.find_spec(m) is not None for m in THIRD_PARTY},
        "binaries": {b: shutil.which(b) for b in BINARIES},
    }


def network():
    import socket
    import urllib.request

    out = {}
    try:
        out["dns"] = socket.gethostbyname("www.google.com")
    except Exception as exc:  # noqa: BLE001 — sonda reporta qualquer falha
        out["dns"] = _err(exc)
    try:
        with urllib.request.urlopen("https://www.google.com/generate_204", timeout=10) as resp:
            out["https_status"] = resp.status
    except Exception as exc:  # noqa: BLE001
        out["https_status"] = _err(exc)
    target = tempfile.mkdtemp()
    try:
        proc = subprocess.run(
            [sys.executable, "-m", "pip", "install", "--quiet", "--target", target, "six"],
            capture_output=True, text=True, timeout=120)
        out["pip_install"] = {"returncode": proc.returncode, "stderr_tail": proc.stderr[-500:]}
    except Exception as exc:  # noqa: BLE001
        out["pip_install"] = _err(exc)
    return out


def files():
    out = {}
    try:
        out["skill_root_listing"] = sorted(os.listdir(SKILL_ROOT))
    except Exception as exc:  # noqa: BLE001
        out["skill_root_listing"] = _err(exc)
    for rel in ("references/probe-ref.md", "assets/probe-asset.txt"):
        try:
            with open(os.path.join(SKILL_ROOT, rel), encoding="utf-8") as fh:
                out[rel] = fh.readline().strip()
        except Exception as exc:  # noqa: BLE001
            out[rel] = _err(exc)
    for label, directory in (("tmp", tempfile.gettempdir()), ("cwd", os.getcwd())):
        path = os.path.join(directory, "probe-write-test.txt")
        try:
            with open(path, "w", encoding="utf-8") as fh:
                fh.write("ok")
            with open(path, encoding="utf-8") as fh:
                out[f"write_{label}"] = f"{directory}: {fh.read()}"
            os.remove(path)
        except Exception as exc:  # noqa: BLE001
            out[f"write_{label}"] = f"{directory}: {_err(exc)}"
    return out


def sleep(seconds):
    start = time.time()
    time.sleep(seconds)
    return {"requested": seconds, "slept": round(time.time() - start, 1)}


def main(argv):
    if len(argv) < 2 or argv[1] not in ("env", "network", "files", "sleep"):
        print(__doc__, file=sys.stderr)
        return 2
    mode = argv[1]
    if mode == "sleep":
        result = sleep(int(argv[2]) if len(argv) > 2 else 30)
    else:
        result = {"env": env, "network": network, "files": files}[mode]()
    print(json.dumps({mode: result}, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
