#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
input_stl="${1:-"$script_dir/example/test_object.stl"}"
left_output_stl="${2:-"$script_dir/example/output/mold_left.stl"}"
right_output_stl="${3:-"$script_dir/example/output/mold_right.stl"}"
base_plate_output_stl="${4:-"$script_dir/example/output/base_plate.stl"}"

if (($# > 4)); then
    echo "Usage: $0 [input.stl] [left.stl] [right.stl] [base-plate.stl]" >&2
    exit 2
fi

if ! command -v openscad >/dev/null 2>&1; then
    echo "Error: openscad is not installed or not on PATH." >&2
    exit 127
fi

input_stl="$(realpath -- "$input_stl")"
left_output_stl="$(realpath -m -- "$left_output_stl")"
right_output_stl="$(realpath -m -- "$right_output_stl")"
base_plate_output_stl="$(realpath -m -- "$base_plate_output_stl")"

if [[ ! -f "$input_stl" ]]; then
    echo "Error: input STL not found: $input_stl" >&2
    exit 1
fi

if [[ "$left_output_stl" == "$right_output_stl"
    || "$left_output_stl" == "$base_plate_output_stl"
    || "$right_output_stl" == "$base_plate_output_stl" ]]; then
    echo "Error: each output must be a different file." >&2
    exit 2
fi

if [[ "$left_output_stl" == "$input_stl"
    || "$right_output_stl" == "$input_stl"
    || "$base_plate_output_stl" == "$input_stl" ]]; then
    echo "Error: output files must not overwrite the input STL." >&2
    exit 2
fi

mkdir -p -- \
    "$(dirname -- "$left_output_stl")" \
    "$(dirname -- "$right_output_stl")" \
    "$(dirname -- "$base_plate_output_stl")"

inner_expand="${MOLD_INNER_EXPAND:-6}"
outer_expand="${MOLD_OUTER_EXPAND:-5}"
cross_width="${MOLD_CROSS_WIDTH:-8}"
cross_extent="${MOLD_CROSS_EXTENT:-3}"
filling_hole_diameter="${MOLD_FILLING_HOLE_DIAMETER:-30}"
alpha_fraction="${MOLD_ALPHA_FRACTION:-0.005}"
bottom_cut_half_thickness="${MOLD_BOTTOM_CUT_HALF_THICKNESS:-0.001}"
slice_width="${MOLD_SLICE_WIDTH:-0.05}"
base_plate_total_extra="${MOLD_BASE_PLATE_TOTAL_EXTRA:-10}"
base_plate_top_z="${MOLD_BASE_PLATE_TOP_Z:-2}"
base_plate_thickness="${MOLD_BASE_PLATE_THICKNESS:-5}"
base_plate_clearance="${MOLD_BASE_PLATE_CLEARANCE:-0.05}"

for parameter in \
    "MOLD_INNER_EXPAND=$inner_expand" \
    "MOLD_OUTER_EXPAND=$outer_expand" \
    "MOLD_CROSS_WIDTH=$cross_width" \
    "MOLD_CROSS_EXTENT=$cross_extent" \
    "MOLD_FILLING_HOLE_DIAMETER=$filling_hole_diameter" \
    "MOLD_ALPHA_FRACTION=$alpha_fraction" \
    "MOLD_BOTTOM_CUT_HALF_THICKNESS=$bottom_cut_half_thickness" \
    "MOLD_SLICE_WIDTH=$slice_width" \
    "MOLD_BASE_PLATE_TOTAL_EXTRA=$base_plate_total_extra" \
    "MOLD_BASE_PLATE_TOP_Z=$base_plate_top_z" \
    "MOLD_BASE_PLATE_THICKNESS=$base_plate_thickness" \
    "MOLD_BASE_PLATE_CLEARANCE=$base_plate_clearance"; do
    name="${parameter%%=*}"
    value="${parameter#*=}"
    if [[ ! "$value" =~ ^[+]?[0-9]+([.][0-9]+)?$ ]] || ! awk -v value="$value" 'BEGIN { exit(value <= 0) }'; then
        echo "Error: $name must be a positive number." >&2
        exit 2
    fi
done

if ! awk -v value="$alpha_fraction" 'BEGIN { exit(value > 0 && value < 1 ? 0 : 1) }'; then
    echo "Error: MOLD_ALPHA_FRACTION must be greater than 0 and less than 1." >&2
    exit 2
fi

max_faces="${MOLD_MAX_FACES:-10000}"
if [[ ! "$max_faces" =~ ^[0-9]+$ ]] || ((max_faces < 4)); then
    echo "Error: MOLD_MAX_FACES must be an integer of at least 4." >&2
    exit 2
fi

venv_dir="$script_dir/.venv"
venv_python="$venv_dir/bin/python"
if [[ ! -x "$venv_python" ]] || ! "$venv_python" -c 'import pymeshlab' >/dev/null 2>&1; then
    "$script_dir/setup_mold_env.sh"
fi
if ! "$venv_python" -c 'import pymeshlab' >/dev/null 2>&1; then
    echo "Error: pymeshlab is unavailable in the local .venv." >&2
    exit 1
fi

temp_dir="$(mktemp -d)"
trap 'rm -rf -- "$temp_dir"' EXIT
processed_stl="$temp_dir/processed.stl"
"$venv_python" "$script_dir/preprocess_mesh.py" "$input_stl" "$processed_stl" \
    --max-faces "$max_faces" \
    --inner-expansion "$inner_expand" \
    --alpha-fraction "$alpha_fraction"

read -r min_x max_x min_y max_y min_z max_z < <(
    "$venv_python" - "$processed_stl" <<'PY'
import math
import re
import struct
import sys
from pathlib import Path

path = Path(sys.argv[1])
data = path.read_bytes()
mins = [math.inf, math.inf, math.inf]
maxs = [-math.inf, -math.inf, -math.inf]
vertex_count = 0

def add_vertex(x, y, z):
    global vertex_count
    vertex = (x, y, z)
    if not all(math.isfinite(value) for value in vertex):
        raise ValueError("STL contains a non-finite vertex")
    for axis, value in enumerate(vertex):
        mins[axis] = min(mins[axis], value)
        maxs[axis] = max(maxs[axis], value)
    vertex_count += 1

if len(data) >= 84:
    triangle_count = struct.unpack_from("<I", data, 80)[0]
    expected_size = 84 + 50 * triangle_count
else:
    expected_size = -1

if expected_size == len(data):
    offset = 84
    for _ in range(triangle_count):
        triangle = struct.unpack_from("<12fH", data, offset)
        offset += 50
        for start in (3, 6, 9):
            add_vertex(*triangle[start:start + 3])
else:
    pattern = re.compile(
        rb"\bvertex\s+"
        rb"([-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?)\s+"
        rb"([-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?)\s+"
        rb"([-+]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][-+]?\d+)?)",
        re.IGNORECASE,
    )
    for match in pattern.finditer(data):
        add_vertex(*(float(value) for value in match.groups()))

if not vertex_count:
    raise SystemExit(f"Error: no STL vertices found in {path}")

print(*(format(value, ".17g") for pair in zip(mins, maxs) for value in pair))
PY
)

input_stl_scad="$("$venv_python" -c 'import json, sys; print(json.dumps(sys.argv[1]))' "$processed_stl")"

openscad_args=(
    -D "input_stl=$input_stl_scad"
    -D "source_min_x=$min_x"
    -D "source_max_x=$max_x"
    -D "source_min_y=$min_y"
    -D "source_max_y=$max_y"
    -D "source_min_z=$min_z"
    -D "source_max_z=$max_z"
    -D "inner_offset=$inner_expand"
    -D "outer_expand=$outer_expand"
    -D "cross_width=$cross_width"
    -D "cross_extent=$cross_extent"
    -D "filling_hole_diameter=$filling_hole_diameter"
    -D "bottom_cut_half_thickness=$bottom_cut_half_thickness"
    -D "slice_width=$slice_width"
    -D "base_plate_total_extra=$base_plate_total_extra"
    -D "base_plate_top_z=$base_plate_top_z"
    -D "base_plate_thickness=$base_plate_thickness"
    -D "base_plate_clearance=$base_plate_clearance"
    "$script_dir/mold_gen.scad"
)

openscad -D 'export_part="silicone_left"' "${openscad_args[@]}" -o "$left_output_stl" &
left_pid=$!
openscad -D 'export_part="silicone_right"' "${openscad_args[@]}" -o "$right_output_stl" &
right_pid=$!
openscad -D 'export_part="base_plate"' "${openscad_args[@]}" -o "$base_plate_output_stl" &
base_plate_pid=$!

left_status=0
right_status=0
base_plate_status=0
if wait "$left_pid"; then
    :
else
    left_status=$?
fi
if wait "$right_pid"; then
    :
else
    right_status=$?
fi
if wait "$base_plate_pid"; then
    :
else
    base_plate_status=$?
fi

if ((left_status != 0 || right_status != 0 || base_plate_status != 0)); then
    ((left_status == 0)) || echo "Error: silicone left export failed (exit $left_status): $left_output_stl" >&2
    ((right_status == 0)) || echo "Error: silicone right export failed (exit $right_status): $right_output_stl" >&2
    ((base_plate_status == 0)) || echo "Error: base plate export failed (exit $base_plate_status): $base_plate_output_stl" >&2
    exit 1
fi
