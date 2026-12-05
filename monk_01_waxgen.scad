/*
input stl: ../monk_01_cleaned.stl

OpenScad script to create a silicone mold with the following steps:
- load the stl file, center it in x and y direction, and move z to start at 0
- create and expand inner_convex by a configurable amount
- create and expand outer_convex by a configurable amount
- create a cross with a configurable bar width
- merge the cross with outer_convex, then subtract inner_convex
*/

$fn = 64;

inner_expand = 5;
outer_expand = 4;
cross_width = 5;
cross_extent = 3;

source_min_x = -23.47457504272461;
source_max_x = 22.667390823364258;
source_min_y = -25.34228515625;
source_max_y = 30.665767669677736;
source_min_z = -21.56313705444336;
source_max_z = 47.35639190673828;

outer_x_size = source_max_x - source_min_x
               + 2 * inner_expand
               + 2 * outer_expand;
outer_y_size = source_max_y - source_min_y
               + 2 * inner_expand
               + 2 * outer_expand;
outer_z_size = source_max_z - source_min_z;
cross_x_size = outer_x_size + cross_extent;
cross_y_size = outer_y_size + cross_extent;

module centered_stl() {
    translate([
        -(source_min_x + source_max_x) / 2,
        -(source_min_y + source_max_y) / 2,
        -source_min_z
    ]) {
        import("../monk_01_cleaned.stl", convexity = 10);
    }
}

module inner_convex() {
    minkowski() {
        hull() {
            centered_stl();
        }
        cube([2 * inner_expand, 2 * inner_expand, 0.01], center = true);
    }
}

module outer_convex() {
    minkowski() {
        hull() {
            inner_convex();
        }
        cube([2 * outer_expand, 2 * outer_expand, 0.01], center = true);
    }
}

module cross() {
    translate([0, 0, outer_z_size / 2]) {
        cube([cross_x_size, cross_width, outer_z_size], center = true);
        cube([cross_width, cross_y_size, outer_z_size], center = true);
    }
}

difference() {
    union() {
        outer_convex();
        cross();
    }
    inner_convex();
}
