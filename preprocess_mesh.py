#!/usr/bin/env python3
import argparse
from pathlib import Path

import pymeshlab


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Repair common STL mesh issues and reduce its triangle count."
    )
    parser.add_argument("input_stl", type=Path)
    parser.add_argument("output_stl", type=Path)
    parser.add_argument("--max-faces", type=int, default=100_000)
    parser.add_argument("--inner-expansion", type=float, default=5.0)
    parser.add_argument("--alpha-fraction", type=float, default=0.005)
    args = parser.parse_args()

    if args.max_faces < 4:
        parser.error("--max-faces must be at least 4.")
    if args.inner_expansion <= 0:
        parser.error("--inner-expansion must be positive.")
    if not 0 < args.alpha_fraction < 1:
        parser.error("--alpha-fraction must be greater than 0 and less than 1.")
    if not args.input_stl.is_file():
        parser.error(f"input STL does not exist: {args.input_stl}")
    if args.input_stl.resolve() == args.output_stl.resolve():
        parser.error("output STL must not overwrite the input.")

    mesh_set = pymeshlab.MeshSet()
    mesh_set.load_new_mesh(str(args.input_stl))
    input_faces = mesh_set.current_mesh().face_number()

    for filter_name in (
        "meshing_remove_duplicate_faces",
        "meshing_remove_duplicate_vertices",
        "meshing_remove_unreferenced_vertices",
        "meshing_repair_non_manifold_edges",
        "meshing_repair_non_manifold_vertices",
    ):
        mesh_set.apply_filter(filter_name)

    repaired_faces = mesh_set.current_mesh().face_number()
    vertices = mesh_set.current_mesh().vertex_matrix()
    dimensions = vertices.max(axis=0) - vertices.min(axis=0)
    diagonal = sum(float(length) ** 2 for length in dimensions) ** 0.5
    if diagonal == 0:
        raise RuntimeError("input mesh has no measurable dimensions.")

    mesh_set.apply_filter(
        "generate_alpha_wrap",
        alpha_fraction=args.alpha_fraction,
        offset_fraction=args.inner_expansion / diagonal,
    )
    wrapped_faces = mesh_set.current_mesh().face_number()
    topology = mesh_set.apply_filter("get_topological_measures")
    if (
        topology["boundary_edges"]
        or topology["non_two_manifold_edges"]
        or topology["non_two_manifold_vertices"]
    ):
        raise RuntimeError("Alpha Wrap did not produce a closed manifold mesh.")

    if wrapped_faces > args.max_faces:
        mesh_set.apply_filter(
            "meshing_decimation_quadric_edge_collapse",
            targetfacenum=args.max_faces,
            preserveboundary=True,
            preservenormal=True,
            preservetopology=True,
            optimalplacement=True,
        )

    output_faces = mesh_set.current_mesh().face_number()
    if output_faces == 0:
        raise RuntimeError("mesh preprocessing produced an empty mesh.")
    if output_faces > args.max_faces:
        raise RuntimeError(
            f"mesh simplification stopped at {output_faces} faces, "
            f"above the requested limit of {args.max_faces}."
        )

    mesh_set.apply_filter("compute_selection_by_self_intersections_per_face")
    self_intersecting_faces = mesh_set.current_mesh().selected_face_number()
    if self_intersecting_faces:
        raise RuntimeError(
            f"preprocessed mesh still has {self_intersecting_faces} "
            "self-intersecting faces."
        )

    args.output_stl.parent.mkdir(parents=True, exist_ok=True)
    mesh_set.save_current_mesh(str(args.output_stl))
    if not args.output_stl.is_file() or args.output_stl.stat().st_size == 0:
        raise RuntimeError(f"failed to write processed mesh: {args.output_stl}")

    print(
        f"Mesh preprocessing: {input_faces} input faces, "
        f"{repaired_faces} after cleanup, {wrapped_faces} after "
        f"{args.inner_expansion:g} mm Alpha Wrap, {output_faces} output faces."
    )


if __name__ == "__main__":
    main()
