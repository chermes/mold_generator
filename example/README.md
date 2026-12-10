# Mold generator example

This example uses the provided low-poly monkey-head STL instead of the default candle mesh. Its source bounds are approximately 27.3 × 20 × 20.2 mm (X × Y × Z). The wrapper repairs the source mesh in a temporary copy before creating the mold.

![OpenSCAD preview of the provided low-poly monkey-head test STL.](images/test-object.png)

## Build the example

Run the generator from the project root:

```bash
./example/generate_example.sh
```

The script runs the mold wrapper, which repairs and reduces a temporary copy with the project-local `.venv`, then passes that copy and its measured bounds to OpenSCAD. It writes the left mold half, right mold half, and base plate STLs to the project-root `output/` directory, then refreshes the input and output preview images in `example/images/`. The source `test_object.stl` is never modified.

The build uses the same defaults as the normal project: a 6 mm Alpha Wrap offset, 5 mm outer expansion, 8 mm cross bars, 30 mm fill hole, a 0.05 mm split, and a 5 mm base plate with 0.05 mm clearance. The base plate top is Z=8 mm. The small test mesh is useful for exercising the complete pipeline; the fill opening is intentionally large relative to this object.

![Example flow from the source mesh through preprocessing and OpenSCAD to the three STL exports.](images/build-flow.svg)

The output files are suitable for opening in a slicer or 3D viewer. Remove the project-root `output/` directory when you no longer need the generated files.

## Output STL previews

These images are OpenSCAD previews rendered from the three exported STL files.

### Left mold half

![Preview of the exported left mold half STL.](images/mold-left.png)

### Right mold half

![Preview of the exported right mold half STL.](images/mold-right.png)

### Base plate

![Preview of the exported base plate STL.](images/base-plate.png)
