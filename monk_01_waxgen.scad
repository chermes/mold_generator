/*
Run build_mold.sh to calculate the input STL bounds and pass them to OpenSCAD.
*/

$fn = 64;

input_stl = "../monk_01_cleaned.stl";
source_min_x = undef;
source_max_x = undef;
source_min_y = undef;
source_max_y = undef;
source_min_z = undef;
source_max_z = undef;

inner_expand = 5;
outer_xy_expand = 5;
outer_top_expand = 4;
cross_width = 8;
cross_extent = 3;
bottom_cut_half_thickness = 0.001;
cut_margin = 1;
slice_width = 0.05;
slice_x = 0;
filling_hole_diameter = 30;
base_plate_total_extra = 10;
base_plate_top_z = 2;
base_plate_thickness = 6;
base_plate_shift_z = -20;
export_part = "silicone_left";

assert(
    !is_undef(source_min_x) && !is_undef(source_max_x)
    && !is_undef(source_min_y) && !is_undef(source_max_y)
    && !is_undef(source_min_z) && !is_undef(source_max_z),
    "Run this model through build_mold.sh to provide STL bounds."
);

source_x_size = source_max_x - source_min_x;
source_y_size = source_max_y - source_min_y;
source_z_size = source_max_z - source_min_z;

inner_x_size = source_x_size + 2 * inner_expand;
inner_y_size = source_y_size + 2 * inner_expand;
inner_z_size = source_z_size + inner_expand;
cross_x_size = inner_x_size + cross_extent;
cross_y_size = inner_y_size + cross_extent;
outer_x_size = cross_x_size + 2 * outer_xy_expand;
outer_y_size = cross_y_size + 2 * outer_xy_expand;
outer_z_size = inner_z_size + outer_top_expand;
outer_center_z = outer_z_size / 2;
base_plate_x_size = outer_x_size + base_plate_total_extra;
base_plate_y_size = outer_y_size + base_plate_total_extra;
base_plate_center_z = base_plate_top_z - base_plate_thickness / 2;
split_extent = outer_x_size + 2 * cut_margin;

module centered_stl() {
    translate([
        -(source_min_x + source_max_x) / 2,
        -(source_min_y + source_max_y) / 2,
        -source_min_z
    ]) {
        import(input_stl, convexity = 10);
    }
}

module inner_convex() {
    minkowski() {
        hull() {
            centered_stl();
        }
        translate([-inner_expand, -inner_expand, 0]) {
            cube([2 * inner_expand, 2 * inner_expand, inner_expand]);
        }
    }
}

module cross_shape() {
    translate([0, 0, inner_z_size / 2]) {
        cube([cross_x_size, cross_width, inner_z_size], center = true);
        cube([cross_width, cross_y_size, inner_z_size], center = true);
    }
}

module silicone_mold() {
    union() {
        inner_convex();
        cross_shape();
    }
}

module outer_3d() {
    minkowski() {
        hull() {
            silicone_mold();
        }
        translate([-outer_xy_expand, -outer_xy_expand, 0]) {
            cube([2 * outer_xy_expand, 2 * outer_xy_expand, outer_top_expand]);
        }
    }
}

module bottom_opening() {
    cube([
        outer_x_size + 2 * cut_margin,
        outer_y_size + 2 * cut_margin,
        2 * bottom_cut_half_thickness
    ], center = true);
}

module x_slice() {
    translate([slice_x, 0, outer_center_z]) {
        cube([
            slice_width,
            outer_y_size + 2 * cut_margin,
            outer_z_size + 2 * cut_margin
        ], center = true);
    }
}

module filling_hole() {
    translate([0, 0, -cut_margin]) {
        cylinder(
            h = outer_z_size + 2 * cut_margin,
            d = filling_hole_diameter
        );
    }
}

module filling_cross() {
    translate([0, 0, outer_center_z]) {
        cube([
            cross_x_size,
            cross_width,
            outer_z_size + 2 * cut_margin
        ], center = true);
        cube([
            cross_width,
            cross_y_size,
            outer_z_size + 2 * cut_margin
        ], center = true);
    }
}

module outer_shell() {
    difference() {
        outer_3d();
        silicone_mold();
        bottom_opening();
        x_slice();
        filling_hole();
        filling_cross();
    }
}

module mold_left() {
    intersection() {
        outer_shell();
        translate([-split_extent / 2, 0, outer_center_z]) {
            cube([
                split_extent,
                outer_y_size + 2 * cut_margin,
                outer_z_size + 2 * cut_margin
            ], center = true);
        }
    }
}

module mold_right() {
    intersection() {
        outer_shell();
        translate([split_extent / 2, 0, outer_center_z]) {
            cube([
                split_extent,
                outer_y_size + 2 * cut_margin,
                outer_z_size + 2 * cut_margin
            ], center = true);
        }
    }
}

module base_plate() {
    translate([0, 0, base_plate_shift_z]) {
        difference() {
            translate([0, 0, base_plate_center_z]) {
                cube([
                    base_plate_x_size,
                    base_plate_y_size,
                    base_plate_thickness
                ], center = true);
            }
            silicone_mold();
        }
    }
}

if (export_part == "silicone_left") {
    mold_left();
} else if (export_part == "silicone_right") {
    mold_right();
} else if (export_part == "base_plate") {
    base_plate();
} else {
    assert(false, "export_part must be 'silicone_left', 'silicone_right', or 'base_plate'.");
}
