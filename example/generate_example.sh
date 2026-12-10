#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
project_dir="$(dirname -- "$script_dir")"
output_dir="$project_dir/output"
images_dir="$script_dir/images"
venv_python="$project_dir/.venv/bin/python"

if (($# > 0)); then
    echo "Usage: $0" >&2
    exit 2
fi

if ! command -v openscad >/dev/null 2>&1; then
    echo "Error: openscad is not installed or not on PATH." >&2
    exit 127
fi

mkdir -p -- "$output_dir" "$images_dir"
"$project_dir/build_mold.sh" \
    "$script_dir/test_object.stl" \
    "$output_dir/mold_left.stl" \
    "$output_dir/mold_right.stl" \
    "$output_dir/base_plate.stl"

if [[ ! -x "$venv_python" ]]; then
    echo "Error: project-local Python environment is unavailable after the mold build." >&2
    exit 1
fi

temp_dir="$(mktemp -d)"
trap 'rm -rf -- "$temp_dir"' EXIT

render_preview() {
    local stl_path="$1"
    local png_path="$2"
    local scene_path="$temp_dir/preview.scad"

    "$venv_python" -c \
        'import json, sys; print("import(" + json.dumps(sys.argv[1]) + ", convexity=10);")' \
        "$stl_path" > "$scene_path"
    openscad -o "$png_path" \
        --imgsize=700,500 \
        --autocenter \
        --viewall \
        --projection=o \
        --colorscheme=Tomorrow \
        "$scene_path"
}

render_preview "$script_dir/test_object.stl" "$images_dir/test-object.png"
render_preview "$output_dir/mold_left.stl" "$images_dir/mold-left.png"
render_preview "$output_dir/mold_right.stl" "$images_dir/mold-right.png"
render_preview "$output_dir/base_plate.stl" "$images_dir/base-plate.png"

echo "Example generated:"
printf '  STL exports: %s\n' "$output_dir"
printf '  Preview images: %s\n' "$images_dir"
