/*
Run build_mold.sh to repair, expand, and reduce the input STL before importing it.
*/

$fn = 64;

input_stl = "example/test_object.stl";
source_min_x = undef;
source_max_x = undef;
source_min_y = undef;
source_max_y = undef;
source_min_z = undef;
source_max_z = undef;

inner_offset = 6;
outer_expand = 5;
cross_width = 8;
cross_extent = 3;
bottom_cut_half_thickness = 0.001;
cut_margin = 1;
slice_width = 0.05;
slice_x = 0;
filling_hole_diameter = 30;
base_plate_total_extra = 10;
base_plate_top_z = 2;
base_plate_thickness = 5;
base_plate_clearance = 0.05;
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

inner_x_size = source_x_size;
inner_y_size = source_y_size;
inner_z_size = source_z_size;
cross_x_size = inner_x_size + cross_extent;
cross_y_size = inner_y_size + cross_extent;
outer_x_size = cross_x_size + 2 * outer_expand;
outer_y_size = cross_y_size + 2 * outer_expand;
outer_z_size = inner_z_size + 2 * outer_expand;
outer_center_z = inner_z_size / 2;
base_plate_x_size = outer_x_size + base_plate_total_extra;
base_plate_y_size = outer_y_size + base_plate_total_extra;
base_plate_center_z = base_plate_top_z + inner_offset - base_plate_thickness / 2;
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

module inner_hull() {
    centered_stl();
}

module cross_shape() {
    translate([0, 0, inner_z_size / 2]) {
        cube([cross_x_size, cross_width, inner_z_size], center = true);
        cube([cross_width, cross_y_size, inner_z_size], center = true);
    }
}

module silicone_mold() {
    union() {
        inner_hull();
        cross_shape();
    }
}

module outer_3d() {
    hull() {
        for (x = [-outer_expand, outer_expand],
             y = [-outer_expand, outer_expand],
             z = [-outer_expand, outer_expand]) {
            translate([x, y, z]) {
                silicone_mold();
            }
        }
    }
}

module bottom_opening() {
    cut_top_z = inner_offset + bottom_cut_half_thickness;
    cut_bottom_z = -outer_expand - cut_margin;
    translate([0, 0, (cut_top_z + cut_bottom_z) / 2]) {
        cube([
            outer_x_size + 2 * cut_margin,
            outer_y_size + 2 * cut_margin,
            cut_top_z - cut_bottom_z
        ], center = true);
    }
}

module outer_3d_with_bottom_opening() {
    difference() {
        outer_3d();
        bottom_opening();
    }
}

module outer_3d_for_base_plate() {
    hull() {
        for (x = [-base_plate_clearance, base_plate_clearance],
             y = [-base_plate_clearance, base_plate_clearance],
             z = [-base_plate_clearance, base_plate_clearance]) {
            translate([x, y, z]) {
                outer_3d_with_bottom_opening();
            }
        }
    }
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
    translate([0, 0, -outer_expand - cut_margin]) {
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
    difference() {
        translate([0, 0, base_plate_center_z]) {
            cube([
                base_plate_x_size,
                base_plate_y_size,
                base_plate_thickness
            ], center = true);
        }
        outer_3d_for_base_plate();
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
