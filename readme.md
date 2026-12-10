# OpenSCAD Mold Generator

This folder contains an OpenSCAD generator for a two-part mold shell and its base plate.

## Dependencies and installation

The build wrapper requires:

- OpenSCAD's command-line executable (`openscad`)
- Bash
- Python 3 with the `venv` module and `pip`
- GNU `realpath` (provided by `coreutils`)
- Internet access on first setup so `pymeshlab` can be installed into the local virtual environment
- The input STL, `example/test_object.stl` by default

On Ubuntu, Debian, or Ubuntu on WSL, install the command-line dependencies with:

```bash
sudo apt update
sudo apt install openscad python3 python3-venv coreutils
```

For other platforms, install OpenSCAD from the [official downloads page](https://openscad.org/downloads.html). The wrapper is a Bash script and uses GNU `realpath`; on Windows, run it from WSL with these dependencies installed inside WSL.

Check that OpenSCAD is available on `PATH`:

```bash
openscad --version
```

## Python environment

The build wrapper creates `.venv` and installs `pymeshlab` automatically when the environment is missing or the package is unavailable. To create or repair it manually:

```bash
./setup_mold_env.sh
```

The environment is local to this folder and is ignored by Git; the system Python installation is not modified.

## Build

Run the wrapper from this folder:

```bash
./build_mold.sh
```

By default, the wrapper reads `example/test_object.stl` and writes the three exports to `example/output/`:

- `example/output/mold_left.stl`
- `example/output/mold_right.stl`
- `example/output/base_plate.stl`

The wrapper creates the output directories as needed. Existing STL assets in the project root are left untouched.

You can provide a different input STL and/or output paths:

```bash
./build_mold.sh [input.stl] [left.stl] [right.stl] [base-plate.stl]
```

The wrapper preprocesses the STL in a temporary directory, then reads the processed mesh bounds and passes that mesh to OpenSCAD. PyMeshLab repairs common mesh defects and uses an Alpha Wrap offset to prepare the expanded inner shape before OpenSCAD loads it. This approximates the requested 6 mm Minkowski expansion while avoiding OpenSCAD's failing Minkowski operation on this input. The wrap is a geometric approximation and may soften details below its alpha scale. After preprocessing, the three independent OpenSCAD exports run concurrently, reducing total wall time at the cost of higher peak CPU and memory use.

Preprocessing also reduces the mesh to at most 10,000 triangles by default and verifies that the output is closed, manifold, and free of detected self-intersections. This lower limit keeps the all-direction outer hull tractable in OpenSCAD. The input STL is never modified.

Set `MOLD_MAX_FACES` to change the maximum number of triangles:

```bash
MOLD_MAX_FACES=15000 ./build_mold.sh
```

Meshes already below the selected limit are repaired but not decimated. If preprocessing fails, the wrapper stops instead of sending the original mesh to OpenSCAD.

`MOLD_INNER_EXPAND` controls the Alpha Wrap offset in millimeters (default `6`), and `MOLD_ALPHA_FRACTION` controls how closely the wrap follows concave detail (default `0.005`). `MOLD_OUTER_EXPAND` controls the hull expansion in all three axes (default `5`).

The geometry parameters can be overridden with environment variables:

```bash
MOLD_INNER_EXPAND=6 \
MOLD_OUTER_EXPAND=5 \
MOLD_CROSS_WIDTH=8 \
MOLD_CROSS_EXTENT=3 \
MOLD_FILLING_HOLE_DIAMETER=30 \
MOLD_ALPHA_FRACTION=0.005 \
MOLD_BOTTOM_CUT_HALF_THICKNESS=0.001 \
MOLD_SLICE_WIDTH=0.05 \
MOLD_BASE_PLATE_TOTAL_EXTRA=10 \
MOLD_BASE_PLATE_TOP_Z=2 \
MOLD_BASE_PLATE_THICKNESS=5 \
MOLD_BASE_PLATE_CLEARANCE=0.05 \
./build_mold.sh
```

## Generated geometry

- The preprocessed input is centered in X/Y and placed with its lowest Z at zero. PyMeshLab Alpha Wrap approximates a 6 mm expansion while retaining the input's non-convex shape.
- An 8 mm-wide cross is joined to that hull; each cross dimension extends 3 mm beyond the corresponding inner-hull dimension.
- The outer shell is formed from a hull of `silicone_mold` expanded 5 mm in X, Y, and Z, then subtracting `silicone_mold`.
- The shell has a 0.05 mm split at X=0, an open bottom cut at Z=6 mm (±0.001 mm) with material below the cut removed, a 30 mm-diameter vertical fill hole, and a filling cross with the same 8 mm bar width and cross dimensions.
- The base plate is 10 mm larger than the outer rim in each overall X/Y dimension (5 mm extra on each side). It is 5 mm thick and spans Z=+3 to Z=+8, with no Z shift. The subtraction uses `outer_3d` with its bottom opening retained and a configurable 0.05 mm 3D printer clearance (default `MOLD_BASE_PLATE_CLEARANCE=0.05`).

The parameters and geometry are defined in [`mold_gen.scad`](./mold_gen.scad); the wrapper is [`build_mold.sh`](./build_mold.sh).

## Docker

Build the image from the project root:

```bash
docker build -t mold-generator .
```

Mount the input STL read-only and an output directory, then pass the input and three output paths to the image. For the small example mesh:

```bash
mkdir -p example/output
docker run --rm \
  --user "$(id -u):$(id -g)" \
  --env HOME=/tmp \
  --mount "type=bind,source=$PWD/example,target=/input,readonly" \
  --mount "type=bind,source=$PWD/example/output,target=/output" \
  mold-generator \
  /input/test_object.stl \
  /output/mold_left.stl \
  /output/mold_right.stl \
  /output/base_plate.stl
```

The image includes OpenSCAD and a preinstalled project-local Python environment with PyMeshLab 2023.12.post3, matching the filter parameters used by the preprocessing script. The wrapper processes a temporary copy of the input, leaving the mounted source STL unchanged. The image's entrypoint is `build_mold.sh`, so replace `/input/test_object.stl` with another mounted STL path to build a different object.

## Example

See the [example directory](./example/) for a small test STL, build instructions, and images illustrating the preprocessing and mold-export flow.
