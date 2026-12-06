#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
input_stl="${1:-"$script_dir/monk_01_candle.stl"}"
left_output_stl="${2:-"$script_dir/monk_01_silicone_mold_left.stl"}"
right_output_stl="${3:-"$script_dir/monk_01_silicone_mold_right.stl"}"
base_plate_output_stl="${4:-"$script_dir/monk_01_base_plate.stl"}"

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

inner_expand="${MOLD_INNER_EXPAND:-5}"
outer_xy_expand="${MOLD_OUTER_XY_EXPAND:-5}"
cross_width="${MOLD_CROSS_WIDTH:-8}"
cross_extent="${MOLD_CROSS_EXTENT:-3}"
filling_hole_diameter="${MOLD_FILLING_HOLE_DIAMETER:-30}"

for parameter in \
    "MOLD_INNER_EXPAND=$inner_expand" \
    "MOLD_OUTER_XY_EXPAND=$outer_xy_expand" \
    "MOLD_CROSS_WIDTH=$cross_width" \
    "MOLD_CROSS_EXTENT=$cross_extent" \
    "MOLD_FILLING_HOLE_DIAMETER=$filling_hole_diameter"; do
    name="${parameter%%=*}"
    value="${parameter#*=}"
    if [[ ! "$value" =~ ^[+]?[0-9]+([.][0-9]+)?$ ]] || ! awk -v value="$value" 'BEGIN { exit(value <= 0) }'; then
        echo "Error: $name must be a positive number." >&2
        exit 2
    fi
done

read -r min_x max_x min_y max_y min_z max_z < <(
    python3 - "$input_stl" <<'PY'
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

input_stl_scad="$(python3 -c 'import json, sys; print(json.dumps(sys.argv[1]))' "$input_stl")"

openscad_args=(
    -D "input_stl=$input_stl_scad"
    -D "source_min_x=$min_x"
    -D "source_max_x=$max_x"
    -D "source_min_y=$min_y"
    -D "source_max_y=$max_y"
    -D "source_min_z=$min_z"
    -D "source_max_z=$max_z"
    -D "inner_expand=$inner_expand"
    -D "outer_xy_expand=$outer_xy_expand"
    -D "cross_width=$cross_width"
    -D "cross_extent=$cross_extent"
    -D "filling_hole_diameter=$filling_hole_diameter"
    "$script_dir/monk_01_waxgen.scad"
)

openscad -D 'export_part="silicone_left"' "${openscad_args[@]}" -o "$left_output_stl"
openscad -D 'export_part="silicone_right"' "${openscad_args[@]}" -o "$right_output_stl"
openscad -D 'export_part="base_plate"' "${openscad_args[@]}" -o "$base_plate_output_stl"
