#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
venv_dir="$script_dir/.venv"
venv_python="$venv_dir/bin/python"

if [[ ! -x "$venv_python" ]]; then
    if ! command -v python3 >/dev/null 2>&1; then
        echo "Error: python3 is required to create the local virtual environment." >&2
        exit 127
    fi
    python3 -m venv "$venv_dir" || {
        echo "Error: could not create .venv; install your system's Python venv package and retry." >&2
        exit 1
    }
fi

"$venv_python" -m pip install pymeshlab
"$venv_python" -c 'import pymeshlab; from importlib.metadata import version; print("PyMeshLab", version("pymeshlab"), "is ready.")'
