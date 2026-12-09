OpenScad script to create a silicone mold with the following steps:

- load the stl file, center it in x and y direction. Move to in z direction so it starts at 0.
- create the `inner_hull` from the input mesh with a configurable 5 mm PyMeshLab Alpha Wrap offset. This approximates the requested 8-edge-sphere Minkowski expansion while preserving non-convex detail and avoiding OpenSCAD's failing Minkowski operation for this input.
- create a cross with 8 mm bar width from two cubes. The height should be the same as `inner_hull`. The length and width should execeed the `inner_hull` dimensions by 3 mm.
- merge the cross with the inner_hull; this shape will be the `silicone_mold`
- create a 2nd hull from `silicone_mold` using the hull operator by expanding it to 5 mm in x and y direction and 4 mm to the top (3D print wall thickness, make it again a parameter). Name it `outer_3d`.
- subtract the `outer_3d` object by the `silicone_mold` shape.
- open the bottom by subtracting a plate at z-level 0 (+ -0.001)
- create a single plate in x direction with width of 0.05 mm to slice (subtract) the result shape from this slice
- create a filling hole (diameter 30 mm) at the top of the shape (for filling the silicone fluid). The hole can go through the whole mold shape.
- create a filling cross with the same dimensions as the previous one at the top of the shape (for filling the silicone fluid). The cross can go through the whole mold shape.
- Create a base plate starting 2 mm above the z level and having 6 mm thickness towards negative z level. The base plate dimensions should be 10 mm exceeding to the outer rim.
- Subtract the `outer_3d` shape from the base plate. But keep the `outer_3d` shape.
- Move the base plate 20 mm in negative z direction.

It seems that the OpenScript requires the dimension of the input stl. Create a wrapper bash script to set these parameters in the call.
The wrapper should allow to build and export the three shape objects (silicone_mold left /right, base plate) in separate stl file.
Before importing the STL into OpenSCAD, the wrapper must repair and reduce a temporary copy using the project-local Python environment. Keep the original STL unchanged.