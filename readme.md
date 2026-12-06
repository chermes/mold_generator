# OpenSCAD Mold Generator

This folder contains an OpenSCAD generator for a two-part mold shell and its base plate.

## Dependencies and installation

The build wrapper requires:

- OpenSCAD's command-line executable (`openscad`)
- Bash
- Python 3
- GNU `realpath` (provided by `coreutils`)
- The input STL, `monk_01_candle.stl` by default

On Ubuntu, Debian, or Ubuntu on WSL, install the command-line dependencies with:

```bash
sudo apt update
sudo apt install openscad python3 coreutils
```

For other platforms, install OpenSCAD from the [official downloads page](https://openscad.org/downloads.html). The wrapper is a Bash script and uses GNU `realpath`; on Windows, run it from WSL with these dependencies installed inside WSL.

Check that OpenSCAD is available on `PATH`:

```bash
openscad --version
```

## Build

Run the wrapper from this folder:

```bash
./build_mold.sh
```

By default, the wrapper reads `monk_01_candle.stl` and writes:

- `monk_01_silicone_mold_left.stl`
- `monk_01_silicone_mold_right.stl`
- `monk_01_base_plate.stl`

You can provide a different input STL and/or output paths:

```bash
./build_mold.sh [input.stl] [left.stl] [right.stl] [base-plate.stl]
```

The wrapper reads the STL bounds and passes them to OpenSCAD.

The geometry parameters can be overridden with environment variables:

```bash
MOLD_INNER_EXPAND=5 \
MOLD_OUTER_XY_EXPAND=5 \
MOLD_CROSS_WIDTH=8 \
MOLD_CROSS_EXTENT=3 \
MOLD_FILLING_HOLE_DIAMETER=30 \
./build_mold.sh
```

## Generated geometry

- The input mesh is centered in X/Y and placed with its lowest Z at zero. Its convex hull is expanded 5 mm in X/Y and upward.
- An 8 mm-wide cross is joined to that hull; each cross dimension extends 3 mm beyond the corresponding inner-hull dimension.
- The outer shell is formed by expanding the `silicone_mold` hull by 5 mm in X/Y and 4 mm upward, then subtracting `silicone_mold`.
- The shell has a 0.05 mm split at X=0, an open bottom cut at Z=0 (±0.001 mm), a 30 mm-diameter vertical fill hole, and a filling cross with the same 8 mm bar width and cross dimensions.
- The base plate is 10 mm larger than the outer rim in each overall X/Y dimension (5 mm extra on each side). It is 6 mm thick, spans Z=-4 to Z=+2 before being moved 20 mm down, and has the `silicone_mold` shape subtracted from it.

The parameters and geometry are defined in [`monk_01_waxgen.scad`](./monk_01_waxgen.scad); the wrapper is [`build_mold.sh`](./build_mold.sh).
