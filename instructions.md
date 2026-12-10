OpenScad script to create a silicone mold with the following steps:

- load the stl file, center it in x and y direction. Move to in z direction so it starts at 0.
- create the `inner_hull` from the input mesh with a configurable 6 mm PyMeshLab Alpha Wrap offset. This approximates the requested 8-edge-sphere Minkowski expansion while preserving non-convex detail and avoiding OpenSCAD's failing Minkowski operation for this input.
- create a cross with 8 mm bar width from two cubes. The height should be the same as `inner_hull`. The length and width should execeed the `inner_hull` dimensions by 3 mm.
- merge the cross with the inner_hull; this shape will be the `silicone_mold`
- create a 2nd hull from `silicone_mold` using the hull operator and expand it to 5 mm in all directions. Name it `outer_3d`.
- subtract the `outer_3d` object by the `silicone_mold` shape.
- open the bottom at Z=6 mm (Z=0 plus the 6 mm PyMeshLab Alpha Wrap offset, ±0.001 mm), removing material below the cut plane
- create a single plate in x direction with width of 0.05 mm to slice (subtract) the result shape from this slice
- create a filling hole (diameter 30 mm) at the top of the shape (for filling the silicone fluid). The hole can go through the whole mold shape.
- create a filling cross with the same dimensions as the previous one at the top of the shape (for filling the silicone fluid). The cross can go through the whole mold shape.
- Create a base plate whose top is Z=8 mm (2 mm plus the 6 mm PyMeshLab Alpha Wrap offset), with 5 mm thickness extending down. The base plate dimensions should exceed the outer rim by 10 mm.
- Subtract the `outer_3d` shape from the base plate but with additional 3d printer margin (0.05mm). `outer_3d` should already include the bottom opening. But keep the `outer_3d` shape.

It seems that the OpenScript requires the dimension of the input stl. Create a wrapper bash script to set these parameters in the call.
The wrapper should allow to build and export the three shape objects (silicone_mold left /right, base plate) in separate stl file.
Before importing the STL into OpenSCAD, the wrapper must repair and reduce a temporary copy using the project-local Python environment. Keep the original STL unchanged.